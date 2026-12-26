package io.demo.istio.shipping;

import org.springframework.web.bind.annotation.*;

@RestController
public class ShippingController {
    record Shipment(String orderId, String status) {}

    @GetMapping("/shipments/{orderId}")
    public Shipment status(@PathVariable String orderId) {
        return new Shipment(orderId, "PREPARING");
    }
}
