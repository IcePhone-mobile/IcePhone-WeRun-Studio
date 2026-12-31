package com.werun.icephone.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.werun.icephone.entity.MeetingEntity;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Select;

@Mapper
public interface MeetingMapper extends BaseMapper<MeetingEntity> {
    @Select("SELECT * FROM meeting WHERE id = #{id} FOR UPDATE")
    MeetingEntity lockById(String id);
}
