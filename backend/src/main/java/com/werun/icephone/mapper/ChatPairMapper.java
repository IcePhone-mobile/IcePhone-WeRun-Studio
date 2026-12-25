package com.werun.icephone.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.werun.icephone.entity.ChatPairEntity;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Select;

@Mapper
public interface ChatPairMapper extends BaseMapper<ChatPairEntity> {

    @Select("SELECT * FROM im_chat_pair WHERE pair_key = #{pairKey} FOR UPDATE")
    ChatPairEntity lockByPairKey(@Param("pairKey") String pairKey);
}
