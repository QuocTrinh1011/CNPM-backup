package com.cnpm.clothingstore.controller;

import com.cnpm.clothingstore.service.PromotionRuleLibraryService;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/manager/promotion-library")
public class PromotionRuleLibraryController {
    private final PromotionRuleLibraryService service;

    public PromotionRuleLibraryController(PromotionRuleLibraryService service) {
        this.service = service;
    }

    @GetMapping
    public PromotionRuleLibraryService.LibraryView list() {
        return service.list();
    }

    @PostMapping("/invoices")
    public PromotionRuleLibraryService.InvoicePresetView createInvoice(@RequestBody PromotionRuleLibraryService.InvoicePresetInput input) {
        return service.createInvoicePreset(input);
    }

    @PatchMapping("/invoices/{id}")
    public PromotionRuleLibraryService.InvoicePresetView updateInvoice(@PathVariable Long id, @RequestBody PromotionRuleLibraryService.InvoicePresetInput input) {
        return service.updateInvoicePreset(id, input);
    }

    @DeleteMapping("/invoices/{id}")
    public void deleteInvoice(@PathVariable Long id) {
        service.deleteInvoicePreset(id);
    }

    @PostMapping("/products")
    public PromotionRuleLibraryService.ProductPresetView createProduct(@RequestBody PromotionRuleLibraryService.ProductPresetInput input) {
        return service.createProductPreset(input);
    }

    @PatchMapping("/products/{id}")
    public PromotionRuleLibraryService.ProductPresetView updateProduct(@PathVariable Long id, @RequestBody PromotionRuleLibraryService.ProductPresetInput input) {
        return service.updateProductPreset(id, input);
    }

    @DeleteMapping("/products/{id}")
    public void deleteProduct(@PathVariable Long id) {
        service.deleteProductPreset(id);
    }
}
