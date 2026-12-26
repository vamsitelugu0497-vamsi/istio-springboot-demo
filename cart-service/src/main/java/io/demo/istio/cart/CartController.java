package io.demo.istio.cart;

import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

@RestController
public class CartController {
    record Item(String productId, int quantity) {}
    record CartRequest(String customerId, List<Item> items) {}
    record Cart(String id, String customerId, List<Item> items) {}
    private final Map<String, Cart> carts = new ConcurrentHashMap<>();

    @PostMapping("/carts")
    @ResponseStatus(HttpStatus.CREATED)
    public Cart create(@RequestBody CartRequest request) {
        if (request.customerId() == null || request.customerId().isBlank() || request.items() == null
                || request.items().isEmpty() || request.items().stream().anyMatch(i ->
                    i == null || i.productId() == null || i.productId().isBlank() || i.quantity() <= 0))
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Customer and positive-quantity items required");
        var cart = new Cart(UUID.randomUUID().toString(), request.customerId(), List.copyOf(request.items()));
        carts.put(cart.id(), cart);
        return cart;
    }

    @GetMapping("/carts/{id}")
    public Cart get(@PathVariable String id) {
        var cart = carts.get(id);
        if (cart == null) throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Cart not found");
        return cart;
    }
}
