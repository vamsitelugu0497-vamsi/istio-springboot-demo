package io.demo.istio.catalog;

import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

@RestController
public class CatalogController {
    record Product(String id, String name) {}
    record EnrichedProduct(Product product, Map<?, ?> price, Map<?, ?> inventory) {}
    private final Map<String, Product> products = Map.of(
        "p1", new Product("p1", "Keyboard"), "p2", new Product("p2", "Headphones"));
    private final MeshClient mesh;

    public CatalogController(MeshClient mesh) { this.mesh = mesh; }

    @GetMapping("/catalog/products")
    public Object products() { return products.values(); }

    @GetMapping("/catalog/products/{id}")
    public EnrichedProduct product(@PathVariable String id,
            @RequestParam(defaultValue = "normal") String mode,
            @RequestHeader(value = "x-demo-fault", defaultValue = "") String fault) {
        Product product = products.get(id);
        if (product == null) throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Product not found");
        String path = switch (mode) {
            case "normal" -> "/prices/" + id;
            case "slow" -> "/prices/" + id + "?delayMs=2000";
            case "flaky" -> "/prices/" + id + "/flaky";
            default -> throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "mode must be normal, slow or flaky");
        };
        var price = mesh.get("pricing-service", path, Map.of("x-demo-id", UUID.randomUUID().toString(), "x-demo-fault", fault));
        var inventory = mesh.get("inventory-service", "/inventory/" + id, Map.of());
        return new EnrichedProduct(product, price, inventory);
    }
}
