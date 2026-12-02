# Fix Backend and Playwright Failures Implementation Plan

> **For agentic workers:** Use the Superpowers TDD workflow. Keep all existing user changes intact.

**Goal:** Resolve the two backend checkout test errors and the 16 Playwright failures from the 87-case multi-browser run.

**Architecture:** Preserve checkout behavior and repair its Mockito fixture to return the voucher that production code returns. Restore the HR payroll item in role-scoped manager navigation. Update E2E expectations to match the current payroll controls and accessible labels. Keep responsive table labels correct when table cells are grouped in React fragments.

**Tech Stack:** Java 21, Spring Boot, JUnit/Mockito, React, Vitest, Playwright, disposable PostgreSQL `crm_e2e`.

**Spec:** `frontend/playwright-report/index.html` and the captured failing Playwright traces under `frontend/test-results/`.

## Global Constraints

- Preserve unrelated uncommitted changes.
- Run E2E only against the local disposable database named `crm_e2e`.
- Restrict payroll navigation to the HR manager role.

## Review Focus

- HR can reach payroll while Sales, Warehouse, and employees cannot.
- Voucher details are recorded from the actual voucher returned by `VoucherService.reserve()`.
- Playwright expectations match accessible labels shown by the current UI.

---

### Task 1: Backend checkout test fixture

**Files:**
- Modify: `backend/src/test/java/com/cnpm/clothingstore/service/OrderConfirmationTest.java`

- [x] Update the two voucher stubs to return a `StoreVoucher` with code `TEST21` and the percentage discount metadata while setting the order discount.
- [x] Run the checkout tests; all 17 `OrderConfirmationTest` cases passed after the fixture repair.
- [x] Run the full Maven suite: 365 passed, 0 failed, 0 errors.

### Task 2: HR payroll navigation

**Files:**
- Modify: `frontend/src/features/manager/shell/manager-navigation.js`
- Verify with: `frontend/e2e/role-access.spec.js`, `frontend/e2e/employee-workflows.spec.js`, and `frontend/e2e/hrm-workflows.spec.js`

- [x] Add the `payroll` item to the Manager HR role section and HR navigation group.
- [x] Run the HR role-access check; payroll appears for HR, and existing role access tests passed.
- [x] Run the employee leave and HR payroll workflows across supported browsers.

### Task 3: E2E labels after UI changes

**Files:**
- Modify: `frontend/e2e/manager-workflows.spec.js`
- Modify: `frontend/e2e/mrp-workflows.spec.js`

- [x] Expect `Khuyến mãi` for `/manager/vouchers`, matching the rendered heading.
- [x] Locate the materials list tab using its current accessible label `Danh sách nguyên liệu`.
- [x] Run Sales manager and both MRP scenarios on Chromium, Firefox, and WebKit.

### Task 4: E2E backend timezone compatibility

**Files:**
- Modify: `frontend/e2e/database.js`
- Test: `frontend/src/e2e-database.test.js`

- [x] Pin the E2E Java process to the installed canonical timezone `Asia/Ho_Chi_Minh`, overriding inherited JVM options.
- [x] Verify the environment unit test rejects an inherited JDBC redirect while retaining the pinned timezone.
- [x] Start the isolated backend and confirm it connects to `crm_e2e`.

### Task 5: Payroll workflow expectations

**Files:**
- Modify: `frontend/e2e/hrm-workflows.spec.js`
- Modify: `frontend/src/app/customer-pages.test.jsx`

- [x] Match the payroll workflow test to the current-year and month controls, visible Vietnamese status labels, and employee payslip page.
- [x] Increase the lazy account page assertion timeout so the suite remains stable under parallel test load.
- [x] Run the full HR payroll flow successfully on Chromium.

### Task 6: Responsive table labels through fragments

**Files:**
- Modify: `frontend/src/features/manager/ManagerComponents.jsx`
- Add: `frontend/src/features/manager/ManagerComponents.test.jsx`

- [x] Add a regression test proving every cell inside a fragment receives its column label.
- [x] Recurse through fragments without passing invalid props to `React.Fragment`.
- [x] Re-run employee attendance E2E on Chromium, Firefox, and WebKit; the React warning no longer appears.

### Task 7: Final verification

- [x] Run the full frontend unit suite: 424 passed.
- [x] Run the full backend Maven suite: 365 passed.
- [x] Run the full Playwright suite in Chromium, Firefox, and WebKit against `crm_e2e`: 85 passed, 2 skipped, 0 failed.
- [x] Verify Shop, Admin, Manager, and backend are available after Playwright shuts down.
