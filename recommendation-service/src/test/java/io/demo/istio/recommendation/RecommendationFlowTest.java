package io.demo.istio.recommendation;

import java.util.Map;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;

class RecommendationFlowTest {
    @Test void recommendationUsesCatalogDetail() {
        var mesh = new MeshClient() {
            @Override public Map<?, ?> get(String service, String path, Map<String, String> headers) {
                assertEquals("catalog-service", service);
                assertEquals("/catalog/products/p1", path);
                return Map.of("product", Map.of("id", "p1"));
            }
        };
        var result = new RecommendationController(mesh).get("c1");
        assertEquals("c1", result.customerId());
        assertTrue(result.suggestedProductIds().contains("p1"));
        assertTrue(result.featured().containsKey("product"));
    }
}
