package io.demo.istio.inventory;

import java.util.Map;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

@RestController
public class InventoryController {
    record Stock(String productId, int available) {}
    private final Map<String, Integer> stock = Map.of("p1", 12, "p2", 3);

    @GetMapping("/inventory/{id}")
    public Stock stock(@PathVariable String id, @RequestParam(defaultValue = "0") long delayMs)
            throws InterruptedException {
        if (delayMs < 0 || delayMs > 2500) throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "delayMs must be 0-2500");
        if (!stock.containsKey(id)) throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Product not found");
        if (delayMs > 0) Thread.sleep(delayMs); // demo-only: hold a connection for circuit breaking
        return new Stock(id, stock.get(id));
    }
}
