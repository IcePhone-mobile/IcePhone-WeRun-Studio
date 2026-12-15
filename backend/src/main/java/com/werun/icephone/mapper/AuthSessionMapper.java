package com.werun.icephone.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.werun.icephone.entity.AuthSession;
import org.apache.ibatis.annotations.Delete;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Select;
import org.apache.ibatis.annotations.Update;

@Mapper
public interface AuthSessionMapper extends BaseMapper<AuthSession> {
    @Select("SELECT * FROM auth_session WHERE id = #{id} FOR UPDATE")
    AuthSession lockById(String id);

    @Select("SELECT COUNT(*) FROM auth_session WHERE id = #{id} AND user_id = #{userId} "
            + "AND revoked_at IS NULL AND expires_at > #{now}")
    int countActive(String id, String userId, long now);

    @Update("UPDATE auth_session SET refresh_hash = #{hash} WHERE id = #{id}")
    void replaceRefreshHash(String id, String hash);

    @Update("UPDATE auth_session SET revoked_at = #{now} WHERE id = #{id} "
            + "AND user_id = #{userId} AND revoked_at IS NULL")
    void revoke(String id, String userId, long now);

    @Update("UPDATE auth_session SET revoked_at = #{now} WHERE user_id = #{userId} AND revoked_at IS NULL")
    void revokeAll(String userId, long now);

    @Delete("DELETE FROM auth_session WHERE expires_at <= #{now}")
    int deleteExpired(long now);
}
