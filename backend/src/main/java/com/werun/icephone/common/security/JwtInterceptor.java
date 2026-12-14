package com.werun.icephone.common.security;

import com.auth0.jwt.interfaces.DecodedJWT;
import com.werun.icephone.common.exception.BusinessException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;
import org.springframework.util.StringUtils;
import org.springframework.web.servlet.HandlerInterceptor;

@Slf4j
@Component
@RequiredArgsConstructor
public class JwtInterceptor implements HandlerInterceptor {

    private final JwtUtils jwtUtils;

    @Override
    public boolean preHandle(HttpServletRequest request, HttpServletResponse response, Object handler) {
        // 放行预检请求
        if ("OPTIONS".equalsIgnoreCase(request.getMethod())) {
            return true;
        }

        String authHeader = request.getHeader("Authorization");
        if (!StringUtils.hasText(authHeader) || !authHeader.startsWith("Bearer ")) {
            throw new BusinessException(401, "请先登录或登录已过期");
        }

        String token = authHeader.substring(7).trim();
        DecodedJWT jwt = jwtUtils.verifyAndDecode(token);
        if (jwt == null) {
            throw new BusinessException(401, "无效的登录凭证，请重新登录");
        }

        if (jwtUtils.isRefreshToken(jwt)) {
            throw new BusinessException(401, "请使用访问令牌(Access Token)访问接口");
        }

        String userId = jwt.getSubject();
        String phone = jwt.getClaim("phone").asString();
        String role = jwt.getClaim("role").asString();

        UserContext.set(UserContext.CurrentUser.builder()
                .userId(userId)
                .phone(phone)
                .role(role)
                .build());

        return true;
    }

    @Override
    public void afterCompletion(HttpServletRequest request, HttpServletResponse response, Object handler, Exception ex) {
        UserContext.clear();
    }
}
