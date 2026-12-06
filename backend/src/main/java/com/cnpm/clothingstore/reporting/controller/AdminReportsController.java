package com.cnpm.clothingstore.reporting.controller;

import com.cnpm.clothingstore.reporting.service.ManagerReportsService;
import com.cnpm.clothingstore.reporting.service.ProductsYearlyReportService;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/admin/reports")
public class AdminReportsController {
    private final ManagerReportsService reports;
    private final ProductsYearlyReportService productsYearly;

    public AdminReportsController(ManagerReportsService reports, ProductsYearlyReportService productsYearly) {
        this.reports = reports;
        this.productsYearly = productsYearly;
    }

    @GetMapping
    public ManagerReportsService.AdminReportView get(@RequestParam(required = false) Integer year,
                                                      @RequestParam(required = false) Integer quarter,
                                                      @RequestParam(required = false) Integer month,
                                                      @RequestParam(required = false) Integer fromYear) {
        return reports.adminReport(year, quarter, month, fromYear);
    }

    @GetMapping("/quarterly")
    public ManagerReportsService.AdminQuarterlyReport quarterly(@RequestParam(required = false) Integer year) {
        return reports.adminQuarterlyReport(year);
    }

    @GetMapping("/matrix")
    public ManagerReportsService.AdminMatrixReport matrix(@RequestParam(defaultValue = "quarter") String mode,
                                                          @RequestParam(required = false) Integer year) {
        return reports.adminMatrixReport(mode, year);
    }

    @GetMapping("/products/{productId}/quarterly-matrix")
    public ManagerReportsService.ProductQuarterlyMatrix productQuarterlyMatrix(@PathVariable long productId) {
        return reports.productQuarterlyMatrix(productId);
    }

    @GetMapping("/products-yearly")
    public ProductsYearlyReportService.Report productsYearly() {
        return productsYearly.report();
    }
}
