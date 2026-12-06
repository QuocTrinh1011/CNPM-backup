# Backend Controller Feature Packages Design

**Status:** Approved
**Date:** 2026-12-06

## Goal

Replace the catch-all `com.cnpm.clothingstore.controller` package with feature-owned controller packages. Controllers for the same business capability stay together even when their routes serve different portals. Move a service with its feature only when its ownership is clear and it is not shared across features.

## Current state

The root `controller` package contains 33 controllers covering customer storefront, Manager operations, Admin accounts, orders, product catalog, promotions, warehouse and production. Authentication, reporting, workforce and the warehouse employee directory already have feature packages.

`DirectoryController` is the one controller that combines unrelated routes: Admin overview, product search and supplier management. It needs to be split by those route responsibilities while preserving every mapping.

## Design

### Feature ownership

| Feature package | Controllers |
| --- | --- |
| `catalog.controller` | `ProductController`, `AdminProductController`, plus the Admin product-search and Manager product-supplier routes currently in `DirectoryController` |
| `customer.controller` | `AddressController`, `CartController`, `CustomerProfileController`, `ProfileController`, `NotificationController`, `WishlistController`, `AdminCustomerController`, `AdminUserController` |
| `order.controller` | `OrderController`, `AdminOrderController`, `ManagerPaymentController`, `ManagerReturnController` |
| `feedback.controller` | `FeedbackController`, `AdminFeedbackController` |
| `survey.controller` | `SurveyController`, `AdminSurveyController` |
| `voucher.controller` | `VoucherController`, `AdminVoucherController` |
| `promotion.controller` | `PromotionCampaignController`, `PromotionRuleLibraryController` |
| `supplier.controller` | Supplier list/create/update routes currently in `DirectoryController` |
| `admin.controller` | `InternalAccountController`, Admin overview route currently in `DirectoryController` |
| `audit.controller` | `AuditLogController` |
| `warehouse.controller` | Warehouse materials, receipts, approvals, employee tasks, reports, production plans and recipes, alongside the existing warehouse employee directory controller |

The Admin product-search and supplier routes split from `DirectoryController` become controllers in `catalog` and `supplier`. `GET /api/admin/overview` moves to an Admin overview controller. `DirectoryService` remains shared during this pass because its current methods span those three features.

### Service placement

Move feature services beside their controller only when they have one clear feature owner and no cross-feature consumers. Keep shared services and helpers in their current shared packages. `CustomerLifecycleQuery` remains shared because survey recipient flows consume it; `CustomerProfileService` and `CustomerLifecycle` remain shared because their nested types and calculations are used by the shared customer activity/query services; `AdminVoucherService` remains shared because survey reward creation reuses its input and apply methods. Do not move entities, repositories, shared DTOs, configuration or security policy.

Controller and service method bodies remain unchanged except for moving the existing `DirectoryController` handlers into their feature controllers. `AdminPageSupport` has no references and is removed as dead code.

### Compatibility

- Keep all HTTP paths, methods, request and response shapes, validation, status codes, error codes and role checks unchanged.
- Keep nested request and response records with their owning controllers.
- Keep all database entities, repositories and migrations at their current paths.
- Keep Spring component scanning rooted at `com.cnpm.clothingstore`.
- Update test imports and package references only; do not change test assertions.

## Scope exclusions

- No business-rule redesign or controller logic extraction from direct repository calls.
- No changes to authentication, reporting or workforce packages already organized by feature.
- No entity, repository, shared DTO, migration, route, JSON or authorization changes.

## Verification

Use `git diff --check`, compare controller route annotations and request/response declarations with the baseline, and compile production and test sources with the existing compile-only Maven wrapper. Do not execute the test suite under the current session constraint.
