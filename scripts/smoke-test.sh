#!/usr/bin/env bash
set -euo pipefail
BASE="${BASE_URL:-http://127.0.0.1:8088}"
get() { curl -fsS --max-time 30 "$BASE$1"; }
post() { curl -fsS --max-time 30 -H 'Content-Type: application/json' -d "$2" "$BASE$1"; }
get /customers/c1 | jq -e '.id == "c1"'
get /catalog/products/p1 | jq -e '.product.id == "p1" and .price.version == "v1" and .inventory.available == 12'
get /inventory/p1 | jq -e '.available == 12'
cart=$(post /carts '{"customerId":"c1","items":[{"productId":"p1","quantity":2}]}')
cart_id=$(jq -er .id <<<"$cart")
get "/carts/$cart_id" | jq -e '.items[0].quantity == 2'
order=$(post /orders '{"customerId":"c1","productId":"p1","quantity":2,"decline":false}')
order_id=$(jq -er .id <<<"$order")
get "/orders/$order_id" | jq -e '.status == "CONFIRMED" and .payment.status == "APPROVED" and .shipment.status == "PREPARING" and .notification.status == "LOGGED"'
post /orders '{"customerId":"c1","productId":"p1","quantity":1,"decline":true}' | jq -e '.status == "DECLINED" and .shipment.status == "NOT_CREATED"'
get /recommendations/c1 | jq -e '.featured.product.id == "p1" and .suggestedProductIds == ["p1","p2"]'
echo 'Baseline smoke checks passed.'
