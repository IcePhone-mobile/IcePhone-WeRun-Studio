package com.werun.icephone.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.werun.icephone.entity.UserEntity;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Result;
import org.apache.ibatis.annotations.Results;
import org.apache.ibatis.annotations.Select;
import org.apache.ibatis.annotations.Update;

@Mapper
public interface UserMapper extends BaseMapper<UserEntity> {
    @Select("SELECT * FROM sys_user WHERE id = #{id} FOR UPDATE")
    @Results(@Result(column = "is_department_lead", property = "departmentLead"))
    UserEntity lockById(String id);

    @Update("UPDATE sys_user SET password = #{hash}, update_time = CURRENT_TIMESTAMP WHERE id = #{id}")
    void updatePassword(String id, String hash);
}
