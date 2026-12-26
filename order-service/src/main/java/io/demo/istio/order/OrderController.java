package io.demo.istio.order;

import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

@RestController
public class OrderController {
    record OrderRequest(String customerId, String productId, int quantity, boolean decline) {}
    record Order(String id, String status, Map<?, ?> customer, Map<?, ?> inventory,
                 Map<?, ?> payment, Map<?, ?> shipment, Map<?, ?> notification) {}
    private final MeshClient mesh;
    private final Map<String, Order> orders = new ConcurrentHashMap<>();
    public OrderController(MeshClient mesh) { this.mesh = mesh; }

    @PostMapping("/orders")
    @ResponseStatus(HttpStatus.CREATED)
    public Order create(@RequestBody OrderRequest r) {
        if (r.customerId() == null || !r.customerId().matches("c[0-9]+")
             || r.productId() == null || !r.productId().matches("p[0-9]+") || r.quantity() <= 0)
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Valid customerId, productId and quantity required");
        var customer = mesh.get("customer-service", "/customers/" + r.customerId(), Map.of());
        var stock = mesh.get("inventory-service", "/inventory/" + r.productId(), Map.of());
        if (((Number) stock.get("available")).intValue() < r.quantity())
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Insufficient stock");
        String id = UUID.randomUUID().toString();
        var payment = mesh.post("payment-service", "/payments", Map.of("orderId", id, "decline", r.decline()));
        boolean approved = "APPROVED".equals(payment.get("status"));
        String status = approved ? "CONFIRMED" : "DECLINED";
        var shipment = approved ? mesh.get("shipping-service", "/shipments/" + id, Map.of()) : Map.of("status", "NOT_CREATED");
        var notification = mesh.post("notification-service", "/notifications", Map.of("orderId", id, "status", status));
        var order = new Order(id, status, customer, stock, payment, shipment, notification);
        orders.put(id, order);
        return order;
    }

    @GetMapping("/orders/{id}")
    public Order get(@PathVariable String id) {
        var order = orders.get(id);
        if (order == null) throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Order not found");
        return order;
    }
}
