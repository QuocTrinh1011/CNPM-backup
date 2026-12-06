# Backend Controller Feature Packages Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use `superpowers:executing-plans` to implement this plan task by task.

**Goal:** Replace the root catch-all controller package with feature-owned controller and service packages without changing HTTP or business behavior.

**Architecture:** Group controllers by business feature across portal roles. Move single-owner services into the same feature package. Keep cross-feature services, persistence, shared DTOs, security and configuration in their shared packages. Split the mixed `DirectoryController` handlers into catalog, supplier and admin overview controllers while keeping `DirectoryService` shared.

**Tech stack:** Java 21, Spring Boot, Spring Data JPA, Maven.

**Spec:** `docs/superpowers/specs/2026-12-06-backend-controller-feature-packages-design.md`

**Base:** `3131756` (`refactor(frontend): share API transport`)

## Global constraints

- Preserve every route path, HTTP method, request/response contract, validation rule, status/error code and role check.
- Move nested controller request/response records with their controller unchanged.
- Keep test assertions unchanged. Update imports and package references only; align a test package with a moved service when it relies on package-private service methods.
- Do not move entities, repositories, shared DTOs, migrations, configuration or security policy.
- Keep `DirectoryService`, `AdminServiceSupport`, `AuditTrail`, `CustomerActivityService`, `NotificationService`, `VoucherService`, `CampaignProductPricing`, `StockService` and `InventoryMovementService` shared where cross-feature callers depend on them.
- Do not add or run tests. Use compile-only verification with `mvn -DskipTests test-compile` from `backend/`.

## Review focus

- `DirectoryController` currently owns six route mappings. After splitting, the route/method pairs and the supplier list route aliases must be identical.
- Customer and manager routes remain in the same feature package when they represent the same capability, including the `/api/manager/users` customer-management route.
- Order, payment and return controllers continue to depend on the same order service behavior and authorization policy.
- Warehouse employee tasks, approvals, production, stock receipts and reports retain the same route and response declarations.
- `NotificationService`, `VoucherService`, `StockService`, `InventoryMovementService` and `CampaignProductPricing` stay shared because multiple features use them.

---

### Task 1: Create the customer feature package

**Files:**
- Move controllers: `AddressController`, `CartController`, `CustomerProfileController`, `ProfileController`, `NotificationController`, `WishlistController`, `AdminCustomerController`, `AdminUserController` from `controller/` to `customer/controller/`.
- Move services: `AdminUserService` and `CartService` from `service/` to `customer/service/`.
- Keep `CustomerLifecycle`, `CustomerLifecycleQuery`, `CustomerProfileService`, `CustomerActivityService`, `NotificationService` and `AuthService` in their existing shared/auth packages because survey and shared activity/query flows consume them.
- Change `AdminServiceSupport` from package-private to public so feature services can extend the shared helper without moving it.
- Delete unused `controller/AdminPageSupport.java`.
- Update production and test imports for the moved customer types.

**Steps:**

- [ ] Move the listed customer controllers and services; update package declarations and imports without changing method bodies.
- [ ] Update references to `AdminUserService` and `CartService`, including nested records used by controllers and tests; preserve test packages and assertions.
- [ ] Run compile-only verification: `mvn -DskipTests test-compile` from `backend/`.
- [ ] Commit: `refactor: group customer endpoints by feature`.

**Expected:** `BUILD SUCCESS`; customer routes and request/response declarations are unchanged.

### Task 2: Group catalog and supplier endpoints

**Files:**
- Move `ProductController` and `AdminProductController` to `catalog/controller/`; move `AdminProductService` to `catalog/service/`.
- Replace `DirectoryController` with:
  - `AdminOverviewController` in `admin/controller/`, retaining `GET /api/admin/overview`.
  - `AdminProductDirectoryController` in `catalog/controller/`, retaining `GET /api/admin/products` and `PATCH /api/manager/products/{id}/supplier`.
  - `SupplierController` in `supplier/controller/`, retaining supplier list/create/update mappings and aliases.
- Keep `DirectoryService`, `AdminServiceSupport`, `AuditTrail` and shared repositories in their existing packages.
- Update imports and references in production and test sources.

**Steps:**

- [ ] Move the catalog controller/service pair; make required import-only updates.
- [ ] Split `DirectoryController` handlers into the three named controllers, moving each existing handler and nested request record without changing its route or body.
- [ ] Search production/test sources for stale controller and service package references; update them without changing assertions.
- [ ] Run compile-only verification and commit: `refactor: group catalog and supplier endpoints by feature`.

**Expected:** `BUILD SUCCESS`; all original `DirectoryController` route/method pairs remain available exactly once.

### Task 3: Group internal accounts and audit

**Files:**
- Move `InternalAccountController` to `admin/controller/`; move `InternalAccountService` to `admin/service/`.
- Move `AuditLogController` to `audit/controller/`; move `AuditLogQuery` to `audit/service/`.
- Update production and test references to the moved types.

**Steps:**

- [ ] Move the internal-account controller/service pair and the audit-log controller/query pair; update package declarations and imports only.
- [ ] Update test references while preserving test packages and assertions.
- [ ] Run compile-only verification and commit: `refactor: group admin accounts and audit`.

**Expected:** `BUILD SUCCESS`; account and audit routes and role checks remain unchanged.

### Task 4: Create the order feature package

**Files:**
- Move controllers `OrderController`, `AdminOrderController`, `ManagerPaymentController`, `ManagerReturnController` to `order/controller/`.
- Move services `AbandonedOrderScheduler`, `AbandonedOrderWorker`, `AdminOrderService`, `ManagerOrderQuery`, `OrderPromotionService`, `OrderService`, `PaymentCollectionService`, `PaymentReconciliationService`, `PayosService`, `ReturnManagementService` to `order/service/`.
- Move all seven implementation files under `service/order/` to `order/service/`.
- Keep shared `NotificationService`, `VoucherService`, `StockService`, `InventoryMovementService`, `AuditTrail` and `CampaignProductPricing` in place.
- Update all production/test references to moved order types.

**Steps:**

- [ ] Move the listed order controllers and services; update package declarations and imports only.
- [ ] Update test source references to moved order types. Move only tests that access package-private methods into the feature package; preserve all assertions.
- [ ] Run compile-only verification and commit: `refactor: group order flows by feature`.

**Expected:** `BUILD SUCCESS`; checkout, payment, order and return contracts remain unchanged.

### Task 5: Group feedback, survey, voucher and promotion features

**Files:**
- Move `FeedbackController` and `AdminFeedbackController` to `feedback/controller/`; move `AdminFeedbackService` to `feedback/service/`.
- Move `SurveyController` and `AdminSurveyController` to `survey/controller/`; move `AdminSurveyService`, `SurveyRewardService` and `SurveyValidation` to `survey/service/`.
- Move `VoucherController` and `AdminVoucherController` to `voucher/controller/`; keep `AdminVoucherService` shared because survey reward creation reuses its input and apply methods.
- Move `PromotionCampaignController` and `PromotionRuleLibraryController` to `promotion/controller/`; move `PromotionCampaignService` and `PromotionRuleLibraryService` to `promotion/service/`.
- Keep `AdminVoucherService`, `VoucherService`, `CampaignProductPricing`, `NotificationService` and shared DTOs in their existing packages.
- Update production and test imports, including the survey-to-customer query and survey reward-to-voucher service references.

**Steps:**

- [ ] Move feedback and survey controllers/services and update all references.
- [ ] Move voucher and promotion controllers/services and update all references.
- [ ] Run compile-only verification and commit: `refactor: group engagement and promotion features`.

**Expected:** `BUILD SUCCESS`; public/admin endpoints and their response records retain the same declarations.

### Task 6: Group warehouse and production features

**Files:**
- Move controllers `ProductionPlanController`, `ProductRecipeController`, `RawMaterialController`, `RawMaterialReceiptController`, `StockReceiptController`, `WarehouseApprovalController`, `WarehouseEmployeeController`, `WarehouseReportController` to the existing `warehouse/controller/` package beside `WarehouseEmployeeDirectoryController`.
- Move services `FinishedGoodsTransferService`, `ProductionPlanService`, `ProductRecipeService`, `RawMaterialReceiptService`, `RawMaterialService`, `StockReceiptService`, `WarehouseEmployeeAccessService`, `WarehouseReportService`, `WarehouseWorkService` to `warehouse/service/`.
- Move all six implementation files under `service/warehouse/` (`MaterialIssueWorkflow`, `MaterialReturnWorkflow`, `ProductionRunWorkflow`, `WarehousePlanAccess`, `WarehouseWorkValidator`, `WarehouseWorkViewMapper`) to `warehouse/service/`.
- Keep `StockService`, `InventoryMovementService`, `AuditTrail`, shared entities, repositories and DTOs in their existing packages.
- Update production and test imports for the moved warehouse types.

**Steps:**

- [ ] Move the listed warehouse/production controllers, services and internal workflows; update package declarations and imports only.
- [ ] Update test source references while preserving test packages and assertions.
- [ ] Run compile-only verification and commit: `refactor: group warehouse operations by feature`.

**Expected:** `BUILD SUCCESS`; all warehouse and production routes retain their existing mappings and response declarations.

### Task 7: Document and verify the feature package structure

**Files:**
- Update `backend/README.md` package tree to list the feature packages and shared packages.
- Review every controller move and the `DirectoryController` split against the base commit.

**Steps:**

- [ ] Update the backend package tree in `backend/README.md`; remove the obsolete root `controller/` entry.
- [ ] Compare route annotations, request/response declarations, and route aliases against the baseline. Confirm no entity, repository or migration path changed.
- [ ] Run `git diff --check` and final compile-only verification: `mvn -DskipTests test-compile` from `backend/`.
- [ ] Commit: `docs: document backend feature packages`.

**Expected:** `BUILD SUCCESS`; no controller remains in the root `controller` package, and there are no stale imports from moved packages.
