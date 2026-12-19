package com.werun.icephone.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.werun.icephone.entity.CollabTaskEntity;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Select;

@Mapper
public interface CollabTaskMapper extends BaseMapper<CollabTaskEntity> {
    @Select("SELECT * FROM collab_task WHERE id = #{id} FOR UPDATE")
    CollabTaskEntity lockById(String id);
}
