package cn.com.xuxiaowei.controller;

import cn.com.xuxiaowei.properties.CustomProperties;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import reactor.core.publisher.Mono;


@Slf4j
@RestController
@RequestMapping("/custom")
public class CustomRestController {

    private CustomProperties customProperties;

    @Autowired
    public void setCustomProperties(CustomProperties customProperties) {
        this.customProperties = customProperties;
    }

    @GetMapping("/key")
    public Mono<String> key() {
        String key = customProperties.getKey();
        if (key == null) {
            return Mono.empty();
        }
        return Mono.just(key);
    }

}
