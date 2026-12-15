package com.werun.icephone.common.security;

import com.auth0.jwt.JWT;
import com.auth0.jwt.JWTVerifier;
import com.auth0.jwt.algorithms.Algorithm;
import com.auth0.jwt.exceptions.JWTVerificationException;
import com.auth0.jwt.interfaces.DecodedJWT;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.time.Instant;
import java.util.UUID;

@Component
public class JwtUtils {
    public static final String SESSION_ID = "sid";
    private static final String TOKEN_TYPE = "tokenType";
    private final Algorithm algorithm;
    private final JWTVerifier verifier;
    private final long accessTokenExpireSeconds;
    private final long refreshTokenExpireSeconds;

    public JwtUtils(@Value("${jwt.secret}") String secret,
                    @Value("${jwt.access-token-expire-seconds:1800}") long accessTokenExpireSeconds,
                    @Value("${jwt.refresh-token-expire-seconds:1209600}") long refreshTokenExpireSeconds) {
        if (secret.getBytes(java.nio.charset.StandardCharsets.UTF_8).length < 32) {
            throw new IllegalArgumentException("JWT signing key must be at least 32 bytes");
        }
        if (accessTokenExpireSeconds <= 0 || refreshTokenExpireSeconds <= 0) {
            throw new IllegalArgumentException("JWT lifetimes must be positive");
        }
        this.algorithm = Algorithm.HMAC256(secret);
        this.verifier = JWT.require(algorithm).withClaimPresence("exp").build();
        this.accessTokenExpireSeconds = accessTokenExpireSeconds;
        this.refreshTokenExpireSeconds = refreshTokenExpireSeconds;
    }

    public long getAccessTokenExpireSeconds() {
        return accessTokenExpireSeconds;
    }

    public long getRefreshTokenExpireSeconds() {
        return refreshTokenExpireSeconds;
    }

    public String generateAccessToken(String userId, String sid, String phone, String role, long expiresAt) {
        return JWT.create().withSubject(userId).withClaim(SESSION_ID, sid)
                .withClaim(TOKEN_TYPE, "ACCESS").withClaim("phone", phone).withClaim("role", role)
                .withJWTId(UUID.randomUUID().toString())
                .withExpiresAt(Instant.ofEpochSecond(expiresAt)).sign(algorithm);
    }

    public String generateRefreshToken(String userId, String sid, long expiresAt) {
        return JWT.create().withSubject(userId).withClaim(SESSION_ID, sid)
                .withClaim(TOKEN_TYPE, "REFRESH").withJWTId(UUID.randomUUID().toString())
                .withExpiresAt(Instant.ofEpochSecond(expiresAt)).sign(algorithm);
    }

    public DecodedJWT verifyAccess(String token) {
        return verify(token, "ACCESS");
    }

    public DecodedJWT verifyRefresh(String token) {
        return verify(token, "REFRESH");
    }

    private DecodedJWT verify(String token, String type) {
        try {
            DecodedJWT jwt = verifier.verify(token);
            String sid = jwt.getClaim(SESSION_ID).asString();
            return type.equals(jwt.getClaim(TOKEN_TYPE).asString()) && sid != null && sid.length() == 36
                    && jwt.getSubject() != null ? jwt : null;
        } catch (JWTVerificationException e) {
            return null;
        }
    }
}
