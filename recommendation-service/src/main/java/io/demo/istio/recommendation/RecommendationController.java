package io.demo.istio.recommendation;

import java.util.List;
import java.util.Map;
import org.springframework.web.bind.annotation.*;

@RestController
public class RecommendationController {
    record Recommendations(String customerId, List<String> suggestedProductIds, Map<?, ?> featured) {}
    private final MeshClient mesh;
    public RecommendationController(MeshClient mesh) { this.mesh = mesh; }

    @GetMapping("/recommendations/{customerId}")
    public Recommendations get(@PathVariable String customerId) {
        var featured = mesh.get("catalog-service", "/catalog/products/p1", Map.of());
        return new Recommendations(customerId, List.of("p1", "p2"), featured);
    }
}
