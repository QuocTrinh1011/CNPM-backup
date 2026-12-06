package com.cnpm.clothingstore.supplier.controller;

import com.cnpm.clothingstore.entity.Supplier;
import com.cnpm.clothingstore.service.DirectoryService;
import jakarta.validation.Valid;
import org.springframework.data.domain.Page;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class SupplierController {
    private final DirectoryService service;

    public SupplierController(DirectoryService service) {
        this.service = service;
    }

    @GetMapping({"/api/admin/suppliers", "/api/manager/suppliers"})
    public Page<Supplier> suppliers(@RequestParam(defaultValue = "") String q,
                                    @RequestParam(defaultValue = "") String code,
                                    @RequestParam(defaultValue = "") String email,
                                    @RequestParam(defaultValue = "") String phone,
                                    @RequestParam(defaultValue = "") String address,
                                    @RequestParam(required = false) Boolean active,
                                    @RequestParam(defaultValue = "0") int page,
                                    @RequestParam(defaultValue = "20") int size,
                                    @RequestParam(defaultValue = "name") String sort,
                                    @RequestParam(defaultValue = "false") boolean desc) {
        return service.suppliers(q, code, email, phone, address, active, page, size, sort, desc);
    }

    @PostMapping("/api/manager/suppliers")
    @ResponseStatus(HttpStatus.CREATED)
    public Supplier create(@Valid @RequestBody Supplier input) {
        return service.save(null, input);
    }

    @PutMapping("/api/manager/suppliers/{id}")
    public Supplier update(@PathVariable Long id, @Valid @RequestBody Supplier input) {
        return service.save(id, input);
    }
}
