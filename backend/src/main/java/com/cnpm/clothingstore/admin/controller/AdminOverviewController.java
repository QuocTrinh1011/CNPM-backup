package com.cnpm.clothingstore.admin.controller;

import com.cnpm.clothingstore.service.DirectoryService;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.Map;

@RestController
public class AdminOverviewController {
    private final DirectoryService service;

    public AdminOverviewController(DirectoryService service) {
        this.service = service;
    }

    @GetMapping("/api/admin/overview")
    public Map<String, Long> overview() {
        return service.overview();
    }
}
