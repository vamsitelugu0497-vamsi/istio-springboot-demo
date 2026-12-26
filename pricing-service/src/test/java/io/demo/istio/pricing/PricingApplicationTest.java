package io.demo.istio.pricing;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.context.TestExecutionListeners;
import org.springframework.test.context.support.DependencyInjectionTestExecutionListener;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest
@AutoConfigureMockMvc
@TestExecutionListeners(listeners = DependencyInjectionTestExecutionListener.class,
    mergeMode = TestExecutionListeners.MergeMode.REPLACE_DEFAULTS)
class PricingApplicationTest {
    @Autowired MockMvc mvc;

    @Test void readinessIsUp() throws Exception {
        mvc.perform(get("/actuator/health/readiness"))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.status").value("UP"));
    }

    @Test void samplePriceAndTransientFailure() throws Exception {
        mvc.perform(get("/prices/p1")).andExpect(status().isOk())
            .andExpect(jsonPath("$.version").value("v1")).andExpect(jsonPath("$.amount").value(1000.0));
        mvc.perform(get("/prices/p1/flaky").header("x-demo-id", "test-unique"))
            .andExpect(status().isServiceUnavailable());
        mvc.perform(get("/prices/p1/flaky").header("x-demo-id", "test-unique"))
            .andExpect(status().isOk()).andExpect(jsonPath("$.attempt").value(2));
    }
}
