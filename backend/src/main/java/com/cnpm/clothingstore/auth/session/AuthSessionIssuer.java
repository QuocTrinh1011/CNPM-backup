package com.cnpm.clothingstore.auth.session;

import com.cnpm.clothingstore.entity.RefreshToken;
import com.cnpm.clothingstore.entity.User;
import com.cnpm.clothingstore.repository.RefreshTokenRepository;
import com.cnpm.clothingstore.security.JwtTokenService;
import com.cnpm.clothingstore.security.TokenDigests;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Duration;
import java.time.Instant;
import java.util.UUID;

@Service
public class AuthSessionIssuer {
    private final RefreshTokenRepository refreshTokens;
    private final JwtTokenService jwt;

    @Value("${app.auth.refresh-days:30}")
    private long refreshDays;

    @Value("${app.auth.access-minutes:15}")
    private long accessMinutes;

    public AuthSessionIssuer(RefreshTokenRepository refreshTokens, JwtTokenService jwt) {
        this.refreshTokens = refreshTokens;
        this.jwt = jwt;
    }

    @Transactional
    public IssuedTokens issue(User user, String audience, String familyId) {
        String rawRefreshToken = UUID.randomUUID() + "." + UUID.randomUUID();
        RefreshToken token = new RefreshToken();
        token.setUser(user);
        token.setAudience(audience);
        token.setFamilyId(familyId);
        token.setTokenHash(TokenDigests.sha256(rawRefreshToken));
        token.setExpiresAt(Instant.now().plus(Duration.ofDays(refreshDays)));
        refreshTokens.save(token);

        return new IssuedTokens(
                jwt.issue(user.getId(), audience), rawRefreshToken, accessMinutes * 60);
    }

    public record IssuedTokens(String accessToken, String refreshToken, long expiresInSeconds) {}
}
