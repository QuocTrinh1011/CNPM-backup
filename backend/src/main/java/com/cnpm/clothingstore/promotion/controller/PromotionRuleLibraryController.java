package com.cnpm.clothingstore.promotion.controller;

import com.cnpm.clothingstore.promotion.service.*;

import com.cnpm.clothingstore.promotion.service.PromotionRuleLibraryService;
import com.cnpm.clothingstore.promotion.service.PromotionCampaignService;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/manager/promotion-library")
public class PromotionRuleLibraryController {
    private final PromotionRuleLibraryService service;
    private final PromotionCampaignService campaigns;

    public PromotionRuleLibraryController(
            PromotionRuleLibraryService service, PromotionCampaignService campaigns) {
        this.service = service;
        this.campaigns = campaigns;
    }

    @PatchMapping("/campaigns/{campaignId}/products/{ruleId}")
    @ResponseStatus(org.springframework.http.HttpStatus.NO_CONTENT)
    public void updateCampaignProduct(
            @PathVariable Long campaignId,
            @PathVariable Long ruleId,
            @RequestBody PromotionCampaignService.ProductRuleInput input) {
        campaigns.updateProductRule(campaignId, ruleId, input);
    }

    @PatchMapping("/campaigns/{campaignId}/invoices/{ruleId}")
    @ResponseStatus(org.springframework.http.HttpStatus.NO_CONTENT)
    public void updateCampaignInvoice(
            @PathVariable Long campaignId,
            @PathVariable Long ruleId,
            @RequestBody PromotionCampaignService.InvoiceRuleInput input) {
        campaigns.updateInvoiceRule(campaignId, ruleId, input);
    }

    @GetMapping
    public PromotionRuleLibraryService.LibraryView list() {
        return service.list();
    }

    @PatchMapping("/catalog-sales/{id}")
    @ResponseStatus(org.springframework.http.HttpStatus.NO_CONTENT)
    public void updateCatalogSaleLimit(
            @PathVariable Long id,
            @RequestBody PromotionRuleLibraryService.CatalogSaleLimitInput input) {
        service.updateCatalogSaleLimit(id, input);
    }

    @PostMapping("/invoices")
    public PromotionRuleLibraryService.InvoicePresetView createInvoice(
            @RequestBody PromotionRuleLibraryService.InvoicePresetInput input) {
        return service.createInvoicePreset(input);
    }

    @PatchMapping("/invoices/{id}")
    public PromotionRuleLibraryService.InvoicePresetView updateInvoice(
            @PathVariable Long id,
            @RequestBody PromotionRuleLibraryService.InvoicePresetInput input) {
        return service.updateInvoicePreset(id, input);
    }

    @DeleteMapping("/invoices/{id}")
    @ResponseStatus(org.springframework.http.HttpStatus.NO_CONTENT)
    public void deleteInvoice(@PathVariable Long id) {
        service.deleteInvoicePreset(id);
    }

    @PostMapping("/products")
    public PromotionRuleLibraryService.ProductPresetView createProduct(
            @RequestBody PromotionRuleLibraryService.ProductPresetInput input) {
        return service.createProductPreset(input);
    }

    @PatchMapping("/products/{id}")
    public PromotionRuleLibraryService.ProductPresetView updateProduct(
            @PathVariable Long id,
            @RequestBody PromotionRuleLibraryService.ProductPresetInput input) {
        return service.updateProductPreset(id, input);
    }

    @DeleteMapping("/products/{id}")
    @ResponseStatus(org.springframework.http.HttpStatus.NO_CONTENT)
    public void deleteProduct(@PathVariable Long id) {
        service.deleteProductPreset(id);
    }
}
