# Auth Feature Packages Design

**Status:** Proposed for review

## Goal

Give authentication code clear ownership by portal while sharing the identical session-issuance mechanics. Keep authentication and authorization rules intact, with `security` continuing to own bearer-token verification and role policy.

## Current shape

- Customer, manager, and admin auth controllers are all in `controller/`; their services are all in `service/`.
- Each portal service issues access and refresh tokens. The implementation for creating a refresh token and signing its access token is repeated.
- `AuthService.hash()` is shared by the auth services and `RateLimitFilter`, so the digest helper currently lives on a customer service class.
- `JwtTokenService`, `AdminAccessGuard`, `ManagerRoleAccessPolicy`, and rate-limit code live in `security/`. Workforce services also use `JwtTokenService` to parse the current bearer token.

## Selected design

Group the existing portal flows under one auth feature package, with portal-specific controllers and services. Add one small shared session issuer that owns refresh-token creation and access-token issuance. Keep portal-specific login eligibility, account-state checks, refresh-token rotation, reuse handling, logout, response mapping, and cookie settings in their current portal services. Those rules have different audiences and error contracts, so they should not be forced through a generic policy engine.

Move the SHA-256 string digest helper out of `AuthService` into `security/TokenDigests`, because both auth flows and the rate limiter use it. Leave `JwtTokenService` and authorization policy in `security`; this avoids making the shared security layer depend on portal auth modules.

```text
com.cnpm.clothingstore
├── auth/
│   ├── admin/{controller,service}/
│   ├── customer/{controller,service}/
│   ├── manager/{controller,service}/
│   └── session/AuthSessionIssuer.java
└── security/
    ├── JwtTokenService.java
    ├── TokenDigests.java
    ├── AdminAccessGuard.java
    └── ManagerRoleAccessPolicy.java
```

`AuthSessionIssuer.issue(User user, String audience, String familyId)` returns `IssuedTokens(accessToken, refreshToken, expiresInSeconds)`. It creates the same two-UUID refresh secret, persists only its SHA-256 digest with the existing audience/family/expiry values, and signs the access JWT through `JwtTokenService`. The caller supplies the family ID so login starts a family and refresh continues its existing family. Portal services adapt this result to their existing `Session` records.

`TokenDigests.sha256(String value)` provides the existing UTF-8 SHA-256 hex digest for refresh secrets, password-reset codes, and rate-limit keys.

## Contracts and invariants

- Keep `/api/auth/**`, `/api/manager/auth/**`, and `/api/admin/auth/**` unchanged.
- Keep the `refreshToken`, `managerRefreshToken`, and `adminRefreshToken` cookie names, paths, HttpOnly/SameSite/Secure/Max-Age settings, and response body fields unchanged.
- Keep controller request records and their validation constraints unchanged.
- Keep customer, admin, and manager role checks and their existing error codes/messages unchanged.
- Keep each portal's refresh audience checks, expiry handling, token-family reuse response, and revocation behavior unchanged; the shared issuer owns issuance only.
- Keep entities, repositories, migrations, JWT algorithm, and route authorization policy unchanged.
- Move existing source/test imports to the new packages. Existing tests may receive import or constructor updates needed for compilation; do not add test cases or execute tests under the current verification constraint.

## Alternatives considered

1. **Package moves only:** smallest change, but leaves duplicate issuance code and the digest helper on a customer-specific service. Not selected.
2. **Portal packages plus a shared session issuer:** consolidates the identical issuance work while leaving each portal's security rules local. Selected for lower coupling and a small behavior surface.
3. **One universal auth service or refresh-policy engine:** would combine distinct role eligibility and error behavior behind callback/configuration machinery. Rejected as a larger, shallower abstraction.

## Verification

Run `git diff --check` and `mvn -DskipTests test-compile`. Review the diff to confirm route annotations, cookie attributes, JSON fields, validation constraints, role checks, and refresh error behavior remain unchanged. Test sources compile; the test suite is not executed.
