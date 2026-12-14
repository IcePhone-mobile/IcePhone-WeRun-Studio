package com.werun.icephone.common.security;

import com.auth0.jwt.JWT;
import com.auth0.jwt.JWTVerifier;
import com.auth0.jwt.algorithms.Algorithm;
import com.auth0.jwt.exceptions.JWTVerificationException;
import com.auth0.jwt.interfaces.DecodedJWT;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.util.Date;

@Component
public class JwtUtils {

    public static final String CLAIM_TOKEN_TYPE = "tokenType";
    public static final String TOKEN_TYPE_ACCESS = "ACCESS";
    public static final String TOKEN_TYPE_REFRESH = "REFRESH";

    @Value("${jwt.secret:dev-only-local-jwt-secret-change-in-production}")
    private String secret;

    @Value("${jwt.access-token-expire-seconds:1800}")
    private long accessTokenExpireSeconds;

    @Value("${jwt.refresh-token-expire-seconds:1209600}")
    private long refreshTokenExpireSeconds;

    public long getAccessTokenExpireSeconds() {
        return accessTokenExpireSeconds;
    }

    public long getRefreshTokenExpireSeconds() {
        return refreshTokenExpireSeconds;
    }

    /**
     * 签发短效 Access Token (默认 30 分钟)
     */
    public String generateAccessToken(String userId, String phone, String role) {
        Date now = new Date();
        Date expiresAt = new Date(now.getTime() + accessTokenExpireSeconds * 1000);
        return JWT.create()
                .withSubject(userId)
                .withClaim("phone", phone)
                .withClaim("role", role)
                .withClaim(CLAIM_TOKEN_TYPE, TOKEN_TYPE_ACCESS)
                .withIssuedAt(now)
                .withExpiresAt(expiresAt)
                .sign(Algorithm.HMAC256(secret));
    }

    /**
     * 签发长效 Refresh Token (默认 14 天)
     */
    public String generateRefreshToken(String userId, String phone, String role) {
        Date now = new Date();
        Date expiresAt = new Date(now.getTime() + refreshTokenExpireSeconds * 1000);
        return JWT.create()
                .withSubject(userId)
                .withClaim("phone", phone)
                .withClaim("role", role)
                .withClaim(CLAIM_TOKEN_TYPE, TOKEN_TYPE_REFRESH)
                .withIssuedAt(now)
                .withExpiresAt(expiresAt)
                .sign(Algorithm.HMAC256(secret));
    }

    /**
     * 兼容旧接口：默认生成 Access Token
     */
    public String generateToken(String userId, String phone, String role) {
        return generateAccessToken(userId, phone, role);
    }

    public DecodedJWT verifyAndDecode(String token) {
        try {
            JWTVerifier verifier = JWT.require(Algorithm.HMAC256(secret)).build();
            return verifier.verify(token);
        } catch (JWTVerificationException e) {
            return null;
        }
    }

    public boolean isRefreshToken(DecodedJWT jwt) {
        if (jwt == null) return false;
        String type = jwt.getClaim(CLAIM_TOKEN_TYPE).asString();
        return TOKEN_TYPE_REFRESH.equals(type);
    }

    public boolean isAccessToken(DecodedJWT jwt) {
        if (jwt == null) return false;
        String type = jwt.getClaim(CLAIM_TOKEN_TYPE).asString();
        return TOKEN_TYPE_ACCESS.equals(type) || type == null;
    }

    public String getUserId(String token) {
        DecodedJWT jwt = verifyAndDecode(token);
        return jwt != null ? jwt.getSubject() : null;
    }
}

