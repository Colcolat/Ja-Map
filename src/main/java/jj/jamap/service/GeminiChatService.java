package jj.jamap.service;

import java.math.BigDecimal;
import java.text.NumberFormat;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.stream.Collectors;
import jj.jamap.domain.entity.Incidencia;
import jj.jamap.domain.enums.EstadoIncidencia;
import jj.jamap.domain.enums.TipoIncidencia;
import jj.jamap.dto.chat.ChatMessageDto;
import jj.jamap.dto.chat.ChatRequest;
import jj.jamap.dto.chat.ChatResponse;
import jj.jamap.repository.IncidenciaRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.client.HttpClientErrorException;
import org.springframework.web.client.RestClient;

/**
 * Servicio de asistente conversacional Ja'Map AI inspirado en Colcolat/RunCoach:
 * - Mantiene la API key de Gemini exclusivamente en el backend (nunca en Flutter).
 * - Inyecta en system_instruction el contexto actualizado en vivo desde RDS PostgreSQL.
 * - Degrada de forma elegante (degraded=true) ante falta de llave, limite 429 o fallo de red.
 */
@Service
public class GeminiChatService {

    private static final Logger log = LoggerFactory.getLogger(GeminiChatService.class);
    private static final String GEMINI_BASE_URL = "https://generativelanguage.googleapis.com/v1beta/models";

    private final IncidenciaRepository incidenciaRepository;
    private final RestClient restClient;
    private final String apiKey;
    private final String model;

    public GeminiChatService(
            IncidenciaRepository incidenciaRepository,
            @Value("${app.gemini.api-key:}") String apiKey,
            @Value("${app.gemini.model:gemini-2.5-flash}") String model
    ) {
        this.incidenciaRepository = incidenciaRepository;
        this.restClient = RestClient.builder().build();
        this.apiKey = apiKey == null ? "" : apiKey.trim();
        this.model = (model == null || model.isBlank()) ? "gemini-2.5-flash" : model.trim();
    }

    @Transactional(readOnly = true)
    public ChatResponse responder(ChatRequest request) {
        List<Incidencia> incidencias = incidenciaRepository.findAll().stream()
                .sorted(Comparator.comparing(Incidencia::getPrioridad, Comparator.nullsLast(Comparator.reverseOrder()))
                        .thenComparing(Incidencia::getId))
                .toList();

        if (apiKey.isBlank()) {
            log.info("GeminiChatService: GEMINI_API_KEY no configurada, respondiendo en modo degradado local.");
            return new ChatResponse(
                    construirRespuestaLocal(request.message(), incidencias),
                    true,
                    "local-fallback",
                    incidencias.size()
            );
        }

        String systemPrompt = construirSystemPrompt(incidencias);
        Map<String, Object> body = construirPayloadGemini(systemPrompt, request.message(), request.history());
        String endpoint = GEMINI_BASE_URL + "/" + model + ":generateContent?key=" + apiKey;

        try {
            @SuppressWarnings("unchecked")
            Map<String, Object> response = restClient.post()
                    .uri(endpoint)
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(body)
                    .retrieve()
                    .body(Map.class);

            String text = extraerTextoRespuesta(response);
            if (text != null && !text.isBlank()) {
                return new ChatResponse(text.trim(), false, model, incidencias.size());
            }
            log.warn("Gemini devolvio una respuesta vacia; usando respaldo local.");
        } catch (HttpClientErrorException.TooManyRequests ex) {
            log.warn("Gemini alcanzo limite de cuota (429); degradando a respaldo local.");
        } catch (Exception ex) {
            log.warn("Error consultando Gemini ({}); degradando a respaldo local.", ex.getMessage());
        }

        return new ChatResponse(
                construirRespuestaLocal(request.message(), incidencias),
                true,
                model + "-fallback",
                incidencias.size()
        );
    }

    public String construirSystemPrompt(List<Incidencia> incidencias) {
        long activas = incidencias.stream().filter(i -> i.getEstado() != EstadoIncidencia.CERRADA).count();
        long prioridadAlta = incidencias.stream().filter(i -> i.getPrioridad() != null && i.getPrioridad() >= 50).count();
        int totalReportes = incidencias.stream().mapToInt(i -> i.getReportes().size()).sum();
        BigDecimal costoTotal = incidencias.stream()
                .map(Incidencia::getCostoEstimado)
                .filter(c -> c != null)
                .reduce(BigDecimal.ZERO, BigDecimal::add);

        StringBuilder sb = new StringBuilder();
        sb.append("Eres Ja'Map AI, asistente analitico del sistema de reportes de agua potable en Merida, Yucatan.\n");
        sb.append("Reglas estrictas:\n");
        sb.append("- Responde siempre en espanol, claro, conciso y util (maximo 5 lineas o lista breve).\n");
        sb.append("- Basa tus respuestas UNICAMENTE en el catalogo en vivo de incidencias proporcionado abajo.\n");
        sb.append("- No inventes incidencias, colonias ni montos que no aparezcan en los datos.\n\n");

        sb.append("RESUMEN EN VIVO (AWS RDS):\n");
        sb.append(String.format(
                "- Total incidencias: %d (%d activas, %d cerradas)\n- Prioridad alta (>=50): %d\n- Total reportes agrupados (radio 50m): %d\n- Costo estimado acumulado: $%s MXN\n\n",
                incidencias.size(), activas, incidencias.size() - activas, prioridadAlta, totalReportes, formatearMoneda(costoTotal)
        ));

        sb.append("CATALOGO ACTUAL DE INCIDENCIAS:\n");
        for (Incidencia inc : incidencias) {
            sb.append(String.format(
                    "#%d | %s | %s | Col. %s | %s #%s x %s y %s | Prioridad: %d | Reportes: %d | Costo: %s\n",
                    inc.getId(),
                    inc.getTipo().name(),
                    inc.getEstado().name(),
                    valorSeguro(inc.getColonia()),
                    valorSeguro(inc.getCalle()),
                    valorSeguro(inc.getNumero()),
                    valorSeguro(inc.getCruzamiento1()),
                    valorSeguro(inc.getCruzamiento2()),
                    inc.getPrioridad() == null ? 0 : inc.getPrioridad(),
                    inc.getReportes().size(),
                    inc.getCostoEstimado() == null ? "N/D" : "$" + formatearMoneda(inc.getCostoEstimado()) + " MXN"
            ));
        }
        return sb.toString();
    }

    private Map<String, Object> construirPayloadGemini(
            String systemPrompt,
            String message,
            List<ChatMessageDto> history
    ) {
        List<Map<String, Object>> contents = new ArrayList<>();
        if (history != null) {
            int start = Math.max(0, history.size() - 8);
            for (int i = start; i < history.size(); i++) {
                ChatMessageDto turn = history.get(i);
                if (turn == null || turn.content() == null || turn.content().isBlank()) {
                    continue;
                }
                String role = "assistant".equalsIgnoreCase(turn.role()) || "model".equalsIgnoreCase(turn.role())
                        ? "model"
                        : "user";
                contents.add(Map.of(
                        "role", role,
                        "parts", List.of(Map.of("text", turn.content()))
                ));
            }
        }
        contents.add(Map.of(
                "role", "user",
                "parts", List.of(Map.of("text", message))
        ));

        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("system_instruction", Map.of(
                "parts", List.of(Map.of("text", systemPrompt))
        ));
        payload.put("contents", contents);
        payload.put("generationConfig", Map.of(
                "temperature", 0.3,
                "maxOutputTokens", 1024,
                "thinkingConfig", Map.of("thinkingBudget", 0)
        ));
        return payload;
    }

    @SuppressWarnings("unchecked")
    private String extraerTextoRespuesta(Map<String, Object> response) {
        if (response == null) return null;
        Object candidatesObj = response.get("candidates");
        if (!(candidatesObj instanceof List<?> candidates) || candidates.isEmpty()) return null;
        Object firstObj = candidates.getFirst();
        if (!(firstObj instanceof Map<?, ?> first)) return null;
        Object contentObj = first.get("content");
        if (!(contentObj instanceof Map<?, ?> content)) return null;
        Object partsObj = content.get("parts");
        if (!(partsObj instanceof List<?> parts) || parts.isEmpty()) return null;
        StringBuilder out = new StringBuilder();
        for (Object partObj : parts) {
            if (partObj instanceof Map<?, ?> part && part.get("text") instanceof String text) {
                out.append(text);
            }
        }
        return out.toString();
    }

    /**
     * Respaldo determinista usando los datos reales de RDS si Gemini no esta disponible.
     */
    private String construirRespuestaLocal(String pregunta, List<Incidencia> incidencias) {
        if (incidencias.isEmpty()) {
            return "Actualmente no hay incidencias registradas en el sistema Ja'Map.";
        }
        String q = pregunta == null ? "" : pregunta.toLowerCase(Locale.ROOT);

        if (q.contains("urgent") || q.contains("prioridad") || q.contains("criti")) {
            Incidencia top = incidencias.getFirst();
            return String.format(
                    "La incidencia mas urgente es #%d (%s) en %s #%s, Col. %s, con prioridad P%d y %d reportes agrupados.",
                    top.getId(), top.getTipo().name(), valorSeguro(top.getCalle()), valorSeguro(top.getNumero()),
                    valorSeguro(top.getColonia()), top.getPrioridad(), top.getReportes().size()
            );
        }

        if (q.contains("costo") || q.contains("dinero") || q.contains("presupuesto") || q.contains("caro")) {
            BigDecimal total = incidencias.stream()
                    .map(Incidencia::getCostoEstimado)
                    .filter(c -> c != null)
                    .reduce(BigDecimal.ZERO, BigDecimal::add);
            Incidencia masCara = incidencias.stream()
                    .filter(i -> i.getCostoEstimado() != null)
                    .max(Comparator.comparing(Incidencia::getCostoEstimado))
                    .orElse(incidencias.getFirst());
            return String.format(
                    "El costo estimado total de las %d incidencias es $%s MXN. La de mayor costo es #%d en Col. %s ($%s MXN).",
                    incidencias.size(), formatearMoneda(total), masCara.getId(),
                    valorSeguro(masCara.getColonia()), formatearMoneda(masCara.getCostoEstimado())
            );
        }

        Map<TipoIncidencia, Long> porTipo = incidencias.stream()
                .collect(Collectors.groupingBy(Incidencia::getTipo, Collectors.counting()));
        Incidencia top = incidencias.getFirst();
        return String.format(
                "Hay %d incidencias registradas en Merida (%d fugas en via publica, %d tomas domiciliarias, %d sin servicio y %d baja presion). La de mayor prioridad es #%d en Col. %s (P%d).",
                incidencias.size(),
                porTipo.getOrDefault(TipoIncidencia.FUGA_VIA_PUBLICA, 0L),
                porTipo.getOrDefault(TipoIncidencia.FUGA_TOMA_DOMICILIARIA, 0L),
                porTipo.getOrDefault(TipoIncidencia.SIN_SERVICIO, 0L),
                porTipo.getOrDefault(TipoIncidencia.BAJA_PRESION, 0L),
                top.getId(), valorSeguro(top.getColonia()), top.getPrioridad()
        );
    }

    private static String valorSeguro(String value) {
        return (value == null || value.isBlank()) ? "S/N" : value;
    }

    private static String formatearMoneda(BigDecimal value) {
        if (value == null) return "0";
        return NumberFormat.getNumberInstance(Locale.US).format(value.setScale(0, java.math.RoundingMode.HALF_UP));
    }
}
