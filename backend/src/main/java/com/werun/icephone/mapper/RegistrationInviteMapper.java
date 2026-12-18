package com.werun.icephone.mapper;

import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Update;

@Mapper
public interface RegistrationInviteMapper {

    @Update("""
            <script>
            UPDATE registration_invite
               SET redeemed_at = #{now}, redeemed_by = #{userId}
             WHERE token_hash = #{hash}
               AND grant_type = #{grantType}
               <choose>
                 <when test="organization != null">AND organization = #{organization}</when>
                 <otherwise>AND organization IS NULL</otherwise>
               </choose>
               AND expires_at &gt; #{now}
               AND redeemed_at IS NULL
            </script>
            """)
    int redeem(@Param("hash") String hash, @Param("grantType") String grantType,
               @Param("organization") String organization, @Param("now") long now,
               @Param("userId") String userId);
}
