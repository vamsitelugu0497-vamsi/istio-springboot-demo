package io.demo.istio.catalog;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;

class CatalogFlowTest {
    @Test void callsPricingAndInventoryAndForwardsLabHeader() {
        var calls = new ArrayList<String>();
        var mesh = new MeshClient() {
            @Override public Map<?, ?> get(String service, String path, Map<String, String> headers) {
                calls.add(service + path);
                if (service.equals("pricing-service")) {
                    assertEquals("abort", headers.get("x-demo-fault"));
                    assertNotNull(headers.get("x-demo-id"));
                    return Map.of("version", "v1");
                }
                return Map.of("available", 12);
            }
        };
        var product = new CatalogController(mesh).product("p1", "normal", "abort");
        assertEquals(List.of("pricing-service/prices/p1", "inventory-service/inventory/p1"), calls);
        assertEquals("v1", product.price().get("version"));
        assertEquals(12, product.inventory().get("available"));
    }
}
