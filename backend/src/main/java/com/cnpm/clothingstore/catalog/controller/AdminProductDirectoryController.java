package com.cnpm.clothingstore.catalog.controller;

import com.cnpm.clothingstore.entity.Product;
import com.cnpm.clothingstore.service.DirectoryService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import org.springframework.data.domain.Page;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.math.BigDecimal;

@RestController
public class AdminProductDirectoryController {
    private final DirectoryService service;

    public AdminProductDirectoryController(DirectoryService service) {
        this.service = service;
    }

    @GetMapping("/api/admin/products")
    public Page<Product> products(@RequestParam(defaultValue = "") String q,
                                  @RequestParam(defaultValue = "") String category,
                                  @RequestParam(required = false) Long supplierId,
                                  @RequestParam(required = false) BigDecimal minPrice,
                                  @RequestParam(required = false) BigDecimal maxPrice,
                                  @RequestParam(defaultValue = "") String stock,
                                  @RequestParam(required = false) Boolean active,
                                  @RequestParam(defaultValue = "0") int page,
                                  @RequestParam(defaultValue = "20") int size,
                                  @RequestParam(defaultValue = "createdAt") String sort,
                                  @RequestParam(defaultValue = "true") boolean desc) {
        return service.products(q, category, supplierId, minPrice, maxPrice, stock, active, page, size, sort, desc);
    }

    @PatchMapping("/api/manager/products/{id}/supplier")
    public Product assign(@PathVariable Long id, @Valid @RequestBody Assignment input) {
        return service.assign(id, input.supplierId());
    }

    public record Assignment(@NotNull Long supplierId) { }
}
