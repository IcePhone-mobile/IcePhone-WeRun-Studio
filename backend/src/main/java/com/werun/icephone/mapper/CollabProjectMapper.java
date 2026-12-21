package com.werun.icephone.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.werun.icephone.entity.CollabProjectEntity;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Select;

@Mapper
public interface CollabProjectMapper extends BaseMapper<CollabProjectEntity> {
    @Select("SELECT * FROM collab_project WHERE id = #{id} FOR UPDATE")
    CollabProjectEntity lockById(String id);
}
