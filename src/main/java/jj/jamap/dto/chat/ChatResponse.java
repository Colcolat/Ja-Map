package jj.jamap.dto.chat;

public record ChatResponse(
        String reply,
        boolean degraded,
        String model,
        int incidenciasAnalizadas
) {
}
