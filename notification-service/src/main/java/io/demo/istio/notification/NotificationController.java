package io.demo.istio.notification;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

@RestController
public class NotificationController {
    private static final Logger log = LoggerFactory.getLogger(NotificationController.class);
    record Notification(String orderId, String status) {}
    record Delivery(String status) {}

    @PostMapping("/notifications")
    public Delivery send(@RequestBody Notification notification) {
        if (notification.orderId() == null || notification.status() == null)
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "orderId and status required");
        log.info("SIMULATED notification: order={} status={}", notification.orderId(), notification.status());
        return new Delivery("LOGGED");
    }
}
