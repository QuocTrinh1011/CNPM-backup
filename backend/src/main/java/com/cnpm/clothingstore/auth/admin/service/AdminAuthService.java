package com.cnpm.clothingstore.auth.admin.service;

import com.cnpm.clothingstore.auth.session.AuthSessionIssuer;
import com.cnpm.clothingstore.entity.RefreshToken;
import com.cnpm.clothingstore.entity.User;
import com.cnpm.clothingstore.exception.ApiException;
import com.cnpm.clothingstore.repository.RefreshTokenRepository;
import com.cnpm.clothingstore.repository.UserRepository;
import com.cnpm.clothingstore.security.TokenDigests;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.http.ResponseCookie;

import java.time.Duration;
import java.time.Instant;
import java.util.Locale;
import java.util.UUID;

@Service
public class AdminAuthService {
    private final UserRepository users;
    private final RefreshTokenRepository refreshTokens;
    private final PasswordEncoder encoder;
    private final AuthSessionIssuer sessions;

    @Value("${app.auth.refresh-days:30}")
    private long refreshDays;

    @Value("${app.auth.secure-cookie:false}")
    private boolean secureCookie;

    public AdminAuthService(
            UserRepository users,
            RefreshTokenRepository refreshTokens,
            PasswordEncoder encoder,
            AuthSessionIssuer sessions) {
        this.users = users;
        this.refreshTokens = refreshTokens;
        this.encoder = encoder;
        this.sessions = sessions;
    }

    @Transactional
    public Session login(String email, String password) {
        User user =
                users.findByEmailIgnoreCase(
                                email == null ? "" : email.trim().toLowerCase(Locale.ROOT))
                        .orElse(null);
        if (user == null
                || !"ADMIN".equals(user.getRole())
                || user.getPasswordHash() == null
                || !encoder.matches(password == null ? "" : password, user.getPasswordHash()))
            throw new ApiException(
                    HttpStatus.UNAUTHORIZED,
                    "INVALID_CREDENTIALS",
                    "Thông tin đăng nhập admin không đúng.");
        if ((user.isLocked() || user.getDeletedAt() != null))
            throw new ApiException(
                    HttpStatus.LOCKED, "ACCOUNT_LOCKED", "Tài khoản admin đang bị khóa.");
        return issue(user, UUID.randomUUID().toString());
    }

    @Transactional(noRollbackFor = ApiException.class)
    public Session refresh(String raw) {
        RefreshToken token =
                refreshTokens
                        .findForUpdate(TokenDigests.sha256(raw == null ? "" : raw))
                        .orElseThrow(() -> invalidRefresh());
        if (!"ADMIN".equals(token.getAudience())) throw invalidRefresh();
        if ("ROTATED".equals(token.getStatus())) {
            refreshTokens.revokeFamily(token.getFamilyId(), "REUSE_DETECTED");
            throw invalidRefresh();
        }
        if (!"ACTIVE".equals(token.getStatus()) || token.getExpiresAt().isBefore(Instant.now()))
            throw invalidRefresh();
        token.setStatus("ROTATED");
        token.setRevokeReason("ROTATED");
        token.setRevokedAt(Instant.now());
        refreshTokens.save(token);
        User user = token.getUser();
        if (!"ADMIN".equals(user.getRole()) || (user.isLocked() || user.getDeletedAt() != null))
            throw invalidRefresh();
        return issue(user, token.getFamilyId());
    }

    @Transactional
    public void logout(String raw) {
        if (raw == null || raw.isBlank()) return;
        refreshTokens
                .findForUpdate(TokenDigests.sha256(raw))
                .filter(t -> "ADMIN".equals(t.getAudience()))
                .ifPresent(
                        t -> {
                            if ("ACTIVE".equals(t.getStatus())) {
                                t.setStatus("REVOKED");
                                t.setRevokeReason("LOGOUT");
                                t.setRevokedAt(Instant.now());
                                refreshTokens.save(t);
                            }
                        });
    }

    public ResponseCookie cookie(String raw) {
        return ResponseCookie.from("adminRefreshToken", raw)
                .httpOnly(true)
                .secure(secureCookie)
                .sameSite("Lax")
                .path("/api/admin/auth")
                .maxAge(Duration.ofDays(refreshDays))
                .build();
    }

    public ResponseCookie clearCookie() {
        return ResponseCookie.from("adminRefreshToken", "")
                .httpOnly(true)
                .secure(secureCookie)
                .sameSite("Lax")
                .path("/api/admin/auth")
                .maxAge(Duration.ZERO)
                .build();
    }

    private Session issue(User user, String family) {
        AuthSessionIssuer.IssuedTokens issued = sessions.issue(user, "ADMIN", family);
        return new Session(issued.accessToken(), issued.refreshToken(), user);
    }

    private ApiException invalidRefresh() {
        return new ApiException(
                HttpStatus.UNAUTHORIZED,
                "INVALID_REFRESH_TOKEN",
                "Phiên admin không hợp lệ hoặc đã hết hạn.");
    }

    public record Session(String accessToken, String refreshToken, User user) {}
}
