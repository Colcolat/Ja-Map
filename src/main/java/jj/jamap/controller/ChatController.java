package jj.jamap.controller;

import jakarta.validation.Valid;
import jj.jamap.dto.chat.ChatRequest;
import jj.jamap.dto.chat.ChatResponse;
import jj.jamap.service.GeminiChatService;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/chat")
public class ChatController {

    private final GeminiChatService geminiChatService;

    public ChatController(GeminiChatService geminiChatService) {
        this.geminiChatService = geminiChatService;
    }

    @PostMapping
    public ChatResponse chat(@Valid @RequestBody ChatRequest request) {
        return geminiChatService.responder(request);
    }
}
