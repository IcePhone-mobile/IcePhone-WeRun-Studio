package com.werun.icephone.service;

import com.werun.icephone.common.exception.BusinessException;
import com.werun.icephone.mapper.RegistrationInviteMapper;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.HexFormat;
import java.util.regex.Pattern;

@Service
@RequiredArgsConstructor
public class RegistrationInviteService {

    private static final Pattern CODE = Pattern.compile("[A-Za-z0-9_-]{43}");
    private final RegistrationInviteMapper invites;

    public enum Grant {
        DEPARTMENT_LEAD, TEACHER
    }

    @Transactional(propagation = Propagation.MANDATORY)
    public void redeem(String code, Grant grant, String organization, String userId) {
        if (code == null || code.isBlank()) {
            throw new BusinessException(403, "此身份注册需要有效邀请");
        }
        String token = code.trim();
        // A single conditional update claims the invitation in the registration transaction.
        if (!CODE.matcher(token).matches()
                || invites.redeem(sha256(token), grant.name(), organization, System.currentTimeMillis(), userId) != 1) {
            throw new BusinessException(403, "邀请无效、已过期或与所选身份及部门不匹配");
        }
    }

    private static String sha256(String value) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256")
                    .digest(value.getBytes(StandardCharsets.US_ASCII)));
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException("SHA-256 is unavailable", e);
        }
    }
}
