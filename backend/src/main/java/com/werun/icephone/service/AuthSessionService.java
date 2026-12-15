package com.werun.icephone.service;

import com.auth0.jwt.interfaces.DecodedJWT;
import com.werun.icephone.common.security.JwtUtils;
import com.werun.icephone.dto.auth.TokenRefreshResponse;
import com.werun.icephone.entity.AuthSession;
import com.werun.icephone.entity.UserEntity;
import com.werun.icephone.mapper.AuthSessionMapper;
import com.werun.icephone.mapper.UserMapper;
import lombok.RequiredArgsConstructor;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.Instant;
import java.util.HexFormat;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class AuthSessionService {
    private final AuthSessionMapper sessions;
    private final UserMapper users;
    private final JwtUtils jwtUtils;

    public TokenRefreshResponse open(UserEntity user) {
        long now = now();
        String sid = UUID.randomUUID().toString();
        long expiresAt = now + jwtUtils.getRefreshTokenExpireSeconds();
        TokenRefreshResponse tokens = issue(user, sid, now, expiresAt);
        sessions.insert(AuthSession.builder().id(sid).userId(user.getId()).expiresAt(expiresAt)
                .refreshHash(hash(tokens.getRefreshToken())).build());
        return tokens;
    }

    @Transactional
    public TokenRefreshResponse rotate(String rawToken) {
        DecodedJWT jwt = jwtUtils.verifyRefresh(rawToken);
        if (jwt == null) return null;

        String sid = jwt.getClaim(JwtUtils.SESSION_ID).asString();
        AuthSession session = sessions.lockById(sid);
        long now = now();
        if (session == null || !jwt.getSubject().equals(session.getUserId())
                || session.getRevokedAt() != null || session.getExpiresAt() <= now) return null;

        if (!MessageDigest.isEqual(hash(rawToken).getBytes(StandardCharsets.US_ASCII),
                session.getRefreshHash().getBytes(StandardCharsets.US_ASCII))) {
            // Return normally so the revocation commits before the caller returns a 401.
            sessions.revoke(sid, session.getUserId(), now);
            return null;
        }
        UserEntity user = users.selectById(session.getUserId());
        if (user == null) return null;
        TokenRefreshResponse tokens = issue(user, sid, now, session.getExpiresAt());
        sessions.replaceRefreshHash(sid, hash(tokens.getRefreshToken()));
        return tokens;
    }

    public void logout(String rawToken) {
        DecodedJWT jwt = jwtUtils.verifyRefresh(rawToken);
        if (jwt != null) {
            sessions.revoke(jwt.getClaim(JwtUtils.SESSION_ID).asString(), jwt.getSubject(), now());
        }
    }

    public void revokeAllForUser(String userId) {
        sessions.revokeAll(userId, now());
    }

    public DecodedJWT authenticateAccess(String token) {
        DecodedJWT jwt = jwtUtils.verifyAccess(token);
        return jwt != null && isActive(jwt.getClaim(JwtUtils.SESSION_ID).asString(), jwt.getSubject()) ? jwt : null;
    }

    public boolean isActive(String sid, String userId) {
        return sid != null && userId != null && sessions.countActive(sid, userId, now()) == 1;
    }

    @Scheduled(fixedDelayString = "${jwt.session-cleanup-delay-ms:3600000}", initialDelayString = "${jwt.session-cleanup-delay-ms:3600000}")
    public void purgeExpired() {
        sessions.deleteExpired(now());
    }

    private TokenRefreshResponse issue(UserEntity user, String sid, long now, long expiresAt) {
        long ttl = Math.min(jwtUtils.getAccessTokenExpireSeconds(), expiresAt - now);
        return TokenRefreshResponse.builder()
                .accessToken(jwtUtils.generateAccessToken(user.getId(), sid, user.getPhone(), user.getRole(), now + ttl))
                .refreshToken(jwtUtils.generateRefreshToken(user.getId(), sid, expiresAt))
                .expiresIn(ttl)
                .build();
    }

    private static long now() {
        return Instant.now().getEpochSecond();
    }

    private static String hash(String token) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256")
                    .digest(token.getBytes(StandardCharsets.UTF_8)));
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }
}
