package jj.jamap.dto.chat;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import java.util.List;

public record ChatRequest(
        @NotBlank(message = "El mensaje no puede estar vacio")
        @Size(max = 2000, message = "El mensaje excede el limite de 2000 caracteres")
        String message,
        List<ChatMessageDto> history
) {
}
