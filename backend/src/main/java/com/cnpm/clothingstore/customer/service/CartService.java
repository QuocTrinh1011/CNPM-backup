package com.cnpm.clothingstore.customer.service;

import com.cnpm.clothingstore.service.CampaignProductPricing;
import com.cnpm.clothingstore.entity.*;
import com.cnpm.clothingstore.exception.ApiException;
import com.cnpm.clothingstore.repository.*;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.math.BigDecimal;
import java.util.*;

@Service
public class CartService {
    private final CartItemRepository carts;
    private final ProductRepository products;
    private final CampaignProductPricing pricing;

    public CartService(
            CartItemRepository carts, ProductRepository products, CampaignProductPricing pricing) {
        this.carts = carts;
        this.products = products;
        this.pricing = pricing;
    }

    @Transactional(readOnly = true)
    public CartSummary get(User customer) {
        return summary(carts.findByCustomerIdOrderByIdAsc(customer.getId()));
    }

    @Transactional
    public synchronized CartSummary replace(User customer, List<LineRequest> lines) {
        Map<VariantKey, LineRequest> requested = new LinkedHashMap<>();
        if (lines != null)
            for (LineRequest line : lines) {
                if (line == null || line.productId() == null || line.quantity() < 1)
                    throw invalid();
                String size = normalize(line.size()), color = normalize(line.color());
                VariantKey key = new VariantKey(line.productId(), size, color);
                requested.merge(
                        key,
                        new LineRequest(line.productId(), line.quantity(), size, color),
                        (first, second) ->
                                new LineRequest(
                                        first.productId(),
                                        first.quantity() + second.quantity(),
                                        size,
                                        color));
            }
        Map<VariantKey, Product> requestedProducts = new LinkedHashMap<>();
        for (Map.Entry<VariantKey, LineRequest> entry : requested.entrySet()) {
            LineRequest line = entry.getValue();
            Product product =
                    products.findByIdAndActiveTrue(line.productId())
                            .orElseThrow(
                                    () ->
                                            new ApiException(
                                                    HttpStatus.BAD_REQUEST,
                                                    "INVALID_CART",
                                                    "Sản phẩm trong giỏ không còn khả dụng."));
            if (line.quantity() > product.getStock())
                throw new ApiException(
                        HttpStatus.CONFLICT,
                        "OUT_OF_STOCK",
                        "Sản phẩm " + product.getName() + " không đủ số lượng.");
            requestedProducts.put(entry.getKey(), product);
        }

        Map<VariantKey, CartItem> existing = new LinkedHashMap<>();
        for (CartItem item : carts.findByCustomerIdOrderByIdAsc(customer.getId()))
            existing.put(
                    new VariantKey(
                            item.getProduct().getId(),
                            normalize(item.getSize()),
                            normalize(item.getColor())),
                    item);
        for (Map.Entry<VariantKey, LineRequest> entry : requested.entrySet()) {
            VariantKey key = entry.getKey();
            LineRequest line = entry.getValue();
            CartItem item = existing.remove(key);
            if (item == null) {
                item = new CartItem();
                item.setCustomer(customer);
                item.setProduct(requestedProducts.get(key));
            }
            item.setQuantity(line.quantity());
            item.setSize(key.size());
            item.setColor(key.color());
            carts.save(item);
        }
        if (!existing.isEmpty()) carts.deleteAll(existing.values());
        carts.flush();
        return get(customer);
    }

    @Transactional
    public CartSummary add(User customer, Long productId, int quantity, String size, String color) {
        if (quantity < 1) throw invalid();
        Product p =
                products.findByIdAndActiveTrue(productId)
                        .orElseThrow(
                                () ->
                                        new ApiException(
                                                HttpStatus.NOT_FOUND,
                                                "PRODUCT_NOT_FOUND",
                                                "Không tìm thấy sản phẩm."));
        CartItem item =
                carts.findByCustomerIdAndProductIdAndSizeAndColor(
                                customer.getId(), productId, size, color)
                        .orElseGet(
                                () -> {
                                    CartItem x = new CartItem();
                                    x.setCustomer(customer);
                                    x.setProduct(p);
                                    x.setSize(size);
                                    x.setColor(color);
                                    return x;
                                });
        if (item.getQuantity() + quantity > p.getStock())
            throw new ApiException(
                    HttpStatus.CONFLICT, "OUT_OF_STOCK", "Sản phẩm không đủ số lượng trong kho.");
        item.setQuantity(item.getQuantity() + quantity);
        carts.save(item);
        return get(customer);
    }

    private ApiException invalid() {
        return new ApiException(
                HttpStatus.BAD_REQUEST, "INVALID_CART", "Thông tin giỏ hàng chưa hợp lệ.");
    }

    private String normalize(String value) {
        return value == null || value.isBlank() ? null : value.trim();
    }

    private CartSummary summary(List<CartItem> items) {
        BigDecimal subtotal = BigDecimal.ZERO;
        int count = 0;
        List<CartLine> lines = new ArrayList<>();
        var offers =
                items.isEmpty()
                        ? Map.<Long, CampaignProductPricing.Offer>of()
                        : pricing.currentOffers();
        Map<Long, Integer> available = new HashMap<>();
        for (CartItem item : items) {
            Product product = item.getProduct();
            var offer = offers.get(product.getId());
            BigDecimal salePrice = offer == null ? null : offer.salePrice(product.getPrice());
            BigDecimal regularPrice = product.getPrice();
            int quantity = item.getQuantity();
            Integer quota = offer == null ? null : offer.remaining();
            int discounted = salePrice == null ? 0 : quantity;
            if (quota != null) {
                int remaining = available.getOrDefault(product.getId(), quota);
                discounted = Math.min(discounted, remaining);
                available.put(product.getId(), remaining - discounted);
            }
            BigDecimal total = regularPrice.multiply(BigDecimal.valueOf(quantity));
            if (discounted > 0)
                total =
                        total.subtract(
                                CampaignProductPricing.discount(
                                        regularPrice, discounted, offer.percent()));
            subtotal = subtotal.add(total);
            count += quantity;
            lines.add(
                    new CartLine(
                            product.getId(),
                            product.getName(),
                            product.getImageUrl(),
                            discounted > 0 ? salePrice : regularPrice,
                            quantity,
                            total,
                            product.getStock(),
                            item.getSize(),
                            item.getColor(),
                            regularPrice,
                            salePrice,
                            quota,
                            discounted));
        }
        return new CartSummary(lines, subtotal, count);
    }

    public record LineRequest(Long productId, int quantity, String size, String color) {}

    private record VariantKey(Long productId, String size, String color) {}

    public record CartLine(
            Long productId,
            String name,
            String imageUrl,
            BigDecimal unitPrice,
            int quantity,
            BigDecimal lineTotal,
            int stock,
            String size,
            String color,
            BigDecimal regularPrice,
            BigDecimal salePrice,
            Integer catalogSaleRemaining,
            int discountedQuantity) {}

    public record CartSummary(List<CartLine> items, BigDecimal subtotal, int itemCount) {}
}
