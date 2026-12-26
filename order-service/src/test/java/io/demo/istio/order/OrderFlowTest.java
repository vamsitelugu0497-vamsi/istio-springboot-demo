package io.demo.istio.order;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;

class OrderFlowTest {
    @Test void confirmedOrderCallsAllRequiredServices() {
        var calls = new ArrayList<String>();
        var mesh = new MeshClient() {
            @Override public Map<?, ?> get(String service, String path, Map<String, String> headers) {
                calls.add(service);
                return switch (service) {
                    case "customer-service" -> Map.of("id", "c1");
                    case "inventory-service" -> Map.of("available", 12);
                    case "shipping-service" -> Map.of("status", "PREPARING");
                    default -> throw new AssertionError(service);
                };
            }
            @Override public Map<?, ?> post(String service, String path, Object body) {
                calls.add(service);
                return switch (service) {
                    case "payment-service" -> Map.of("status", "APPROVED");
                    case "notification-service" -> Map.of("status", "LOGGED");
                    default -> throw new AssertionError(service);
                };
            }
        };
        var controller = new OrderController(mesh);
        var order = controller.create(new OrderController.OrderRequest("c1", "p1", 2, false));
        assertEquals("CONFIRMED", order.status());
        assertEquals(order, controller.get(order.id()));
        assertEquals(List.of("customer-service", "inventory-service", "payment-service",
            "shipping-service", "notification-service"), calls);
    }
}
