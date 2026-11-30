package jj.jamap.controller;

import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.greaterThan;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;

@SpringBootTest
@AutoConfigureMockMvc
@TestPropertySource(properties = {
        "app.seed.enabled=true",
        "app.gemini.api-key="
})
class ChatControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @Test
    void postChatSinMensajeDevuelve400() throws Exception {
        mockMvc.perform(post("/chat")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"message\":\"   \"}"))
                .andExpect(status().isBadRequest());
    }

    @Test
    void postChatEnModoDegradadoRespondeConIncidenciaMasUrgente() throws Exception {
        mockMvc.perform(post("/chat")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"message\":\"¿Cuál es la fuga más urgente?\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.degraded").value(true))
                .andExpect(jsonPath("$.incidenciasAnalizadas", greaterThan(0)))
                .andExpect(jsonPath("$.reply", containsString("urgente")));
    }

    @Test
    void postChatConsultaCostosDevuelveMontoMxn() throws Exception {
        mockMvc.perform(post("/chat")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"message\":\"¿Cuál es el costo estimado total?\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.reply", containsString("MXN")));
    }
}
