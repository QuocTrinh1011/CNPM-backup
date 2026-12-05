# Backend Feature Package Refactor Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox syntax for tracking.

**Goal:** Move reporting and workforce application code into feature-oriented packages while preserving current HTTP and database behavior.

**Architecture:** Keep one Spring Boot application and shared persistence packages. Move reporting and workforce controllers/use cases/DTOs together; expose a narrow workforce query for the warehouse employee directory and keep its response mapping in the warehouse controller.

**Tech Stack:** Java 21, Spring Boot 3.4.3, Maven, Spring Data JPA, PostgreSQL.

**Spec:** `docs/superpowers/specs/2026-12-05-backend-feature-packages-design.md`

## Global Constraints

- Keep the current endpoint URLs, methods, authorization, JSON fields, business rules, and database schema.
- Do not add Maven modules, dependencies, migrations, or deployed services.
- Keep JPA entities and Spring Data repositories in their current shared packages.
- Do not run or add tests; run compile-only Maven verification with `-DskipTests` and static diff checks.
- Keep package moves below `com.cnpm.clothingstore` so Spring's existing component scan still covers them.

## Review Focus

- Warehouse employee directory keeps `GET /api/manager/warehouse/employees`, its `id`, `fullName`, `employeeCode` fields, filter, and ordering. Inspect in Task 3 and compile the moved controller.
- Manager and Admin report routes keep their existing mappings and nested response record types. Inspect in Task 1 and compile the moved controllers.
- HR controller routes, request validation, and response DTO fields remain unchanged. Inspect the package-only diff in Task 2 and compile all main/test sources.
- Spring discovers every moved controller/service from the existing root application package. Keep all new packages under `com.cnpm.clothingstore`; compile in each task.
- Employee profile entities/repositories remain where warehouse, auth, and HR code currently use them. Confirm with `git diff --name-status` in Task 4 that no entity/repository paths moved.

---

### Task 1: Group reporting code

**Files:**
- Move: `backend/src/main/java/com/cnpm/clothingstore/controller/AdminReportsController.java` to `backend/src/main/java/com/cnpm/clothingstore/reporting/controller/AdminReportsController.java`
- Move: `backend/src/main/java/com/cnpm/clothingstore/controller/ManagerReportsController.java` to `backend/src/main/java/com/cnpm/clothingstore/reporting/controller/ManagerReportsController.java`
- Move: `backend/src/main/java/com/cnpm/clothingstore/service/ManagerReportsService.java` to `backend/src/main/java/com/cnpm/clothingstore/reporting/service/ManagerReportsService.java`
- Move: `backend/src/main/java/com/cnpm/clothingstore/service/ProductsYearlyReportService.java` to `backend/src/main/java/com/cnpm/clothingstore/reporting/service/ProductsYearlyReportService.java`
- Modify: `backend/src/test/java/com/cnpm/clothingstore/service/ManagerReportsServiceTest.java`
- Modify: `backend/src/test/java/com/cnpm/clothingstore/service/ManagerQueryIntegrationTest.java`

**Interfaces:**
- Consumes: Existing `ManagerReportsService` methods and nested report records; existing `ProductsYearlyReportService.Report`.
- Produces: `com.cnpm.clothingstore.reporting.controller` and `.reporting.service` packages with the same public method and record names.

- [ ] **Step 1: Move the four reporting classes and update package/import declarations.** Keep method bodies, mappings, constructors, SQL, and nested record declarations unchanged.
- [ ] **Step 2: Update the two reporting test sources to import the moved service classes.** Keep test packages and assertions unchanged.
- [ ] **Step 3: Compile production and test sources without running tests.**

Run from `backend/`: `mvn -DskipTests test-compile`

Expected: `BUILD SUCCESS`; test execution is skipped.

- [ ] **Step 4: Commit the reporting package move.**

```bash
git add -A -- backend/src/main/java/com/cnpm/clothingstore/controller/AdminReportsController.java backend/src/main/java/com/cnpm/clothingstore/reporting/controller/AdminReportsController.java backend/src/main/java/com/cnpm/clothingstore/controller/ManagerReportsController.java backend/src/main/java/com/cnpm/clothingstore/reporting/controller/ManagerReportsController.java backend/src/main/java/com/cnpm/clothingstore/service/ManagerReportsService.java backend/src/main/java/com/cnpm/clothingstore/reporting/service/ManagerReportsService.java backend/src/main/java/com/cnpm/clothingstore/service/ProductsYearlyReportService.java backend/src/main/java/com/cnpm/clothingstore/reporting/service/ProductsYearlyReportService.java backend/src/test/java/com/cnpm/clothingstore/service/ManagerReportsServiceTest.java backend/src/test/java/com/cnpm/clothingstore/service/ManagerQueryIntegrationTest.java
git commit -m "refactor: group reporting code by feature"
```

### Task 2: Group workforce application code

**Files:**
- Move controllers from `backend/src/main/java/com/cnpm/clothingstore/controller/` to `backend/src/main/java/com/cnpm/clothingstore/workforce/controller/`: `ManagerEmployeeController.java`, `EmployeeSelfProfileController.java`, `EmployeeAttendanceController.java`, `EmployeeLeaveController.java`, `EmployeePayrollController.java`, `EmployeeReportController.java`.
- Move services from `backend/src/main/java/com/cnpm/clothingstore/service/` to `backend/src/main/java/com/cnpm/clothingstore/workforce/service/`: `ManagerEmployeeService.java`, `EmployeeAccessService.java`, `EmployeeAttendanceService.java`, `EmployeeLeaveService.java`, `EmployeePayrollService.java`, `EmployeeReportService.java`.
- Move `backend/src/main/java/com/cnpm/clothingstore/service/PayrollCalculator.java` and every Java helper in `backend/src/main/java/com/cnpm/clothingstore/service/payroll/` to `backend/src/main/java/com/cnpm/clothingstore/workforce/payroll/`.
- Move all Java DTOs from `backend/src/main/java/com/cnpm/clothingstore/dto/hr/` to `backend/src/main/java/com/cnpm/clothingstore/workforce/dto/hr/`.
- Modify: `backend/src/main/java/com/cnpm/clothingstore/controller/WarehouseEmployeeDirectoryController.java` to import the moved `ManagerEmployeeService` until Task 3 replaces that dependency.
- Modify: `backend/src/test/java/com/cnpm/clothingstore/service/EmployeePayrollServiceTest.java` to import the moved payroll types.

**Interfaces:**
- Consumes: The reporting package from Task 1 is independent. Existing shared entities, repositories, security, exception, and audit packages remain in place.
- Produces: Workforce controller/use-case/DTO/payroll packages; `ManagerEmployeeService` remains available in `com.cnpm.clothingstore.workforce.service` until Task 3 removes its warehouse-directory method.

- [ ] **Step 1: Move the workforce controller, service, payroll helper, and HR DTO files into the specified packages.** Preserve annotations, method bodies, validation, transactions, and DTO fields.
- [ ] **Step 2: Update imports for moved types across `backend/src/main/java` and `backend/src/test/java`.** Keep `WarehouseEmployeeDirectoryController` compiling against `workforce.service.ManagerEmployeeService` for this task.
- [ ] **Step 3: Compile production and test sources without running tests.**

Run from `backend/`: `mvn -DskipTests test-compile`

Expected: `BUILD SUCCESS`; test execution is skipped.

- [ ] **Step 4: Commit the workforce package move.**

```bash
git add -A -- backend/src/main/java/com/cnpm/clothingstore/controller/ManagerEmployeeController.java backend/src/main/java/com/cnpm/clothingstore/workforce/controller/ManagerEmployeeController.java backend/src/main/java/com/cnpm/clothingstore/controller/EmployeeSelfProfileController.java backend/src/main/java/com/cnpm/clothingstore/workforce/controller/EmployeeSelfProfileController.java backend/src/main/java/com/cnpm/clothingstore/controller/EmployeeAttendanceController.java backend/src/main/java/com/cnpm/clothingstore/workforce/controller/EmployeeAttendanceController.java backend/src/main/java/com/cnpm/clothingstore/controller/EmployeeLeaveController.java backend/src/main/java/com/cnpm/clothingstore/workforce/controller/EmployeeLeaveController.java backend/src/main/java/com/cnpm/clothingstore/controller/EmployeePayrollController.java backend/src/main/java/com/cnpm/clothingstore/workforce/controller/EmployeePayrollController.java backend/src/main/java/com/cnpm/clothingstore/controller/EmployeeReportController.java backend/src/main/java/com/cnpm/clothingstore/workforce/controller/EmployeeReportController.java backend/src/main/java/com/cnpm/clothingstore/service/ManagerEmployeeService.java backend/src/main/java/com/cnpm/clothingstore/workforce/service/ManagerEmployeeService.java backend/src/main/java/com/cnpm/clothingstore/service/EmployeeAccessService.java backend/src/main/java/com/cnpm/clothingstore/workforce/service/EmployeeAccessService.java backend/src/main/java/com/cnpm/clothingstore/service/EmployeeAttendanceService.java backend/src/main/java/com/cnpm/clothingstore/workforce/service/EmployeeAttendanceService.java backend/src/main/java/com/cnpm/clothingstore/service/EmployeeLeaveService.java backend/src/main/java/com/cnpm/clothingstore/workforce/service/EmployeeLeaveService.java backend/src/main/java/com/cnpm/clothingstore/service/EmployeePayrollService.java backend/src/main/java/com/cnpm/clothingstore/workforce/service/EmployeePayrollService.java backend/src/main/java/com/cnpm/clothingstore/service/EmployeeReportService.java backend/src/main/java/com/cnpm/clothingstore/workforce/service/EmployeeReportService.java backend/src/main/java/com/cnpm/clothingstore/service/PayrollCalculator.java backend/src/main/java/com/cnpm/clothingstore/workforce/payroll/PayrollCalculator.java backend/src/main/java/com/cnpm/clothingstore/service/payroll backend/src/main/java/com/cnpm/clothingstore/workforce/payroll backend/src/main/java/com/cnpm/clothingstore/dto/hr backend/src/main/java/com/cnpm/clothingstore/workforce/dto/hr backend/src/main/java/com/cnpm/clothingstore/controller/WarehouseEmployeeDirectoryController.java backend/src/test/java/com/cnpm/clothingstore/service/EmployeePayrollServiceTest.java
git commit -m "refactor: group workforce code by feature"
```

### Task 3: Separate warehouse directory from workforce management

**Files:**
- Move: `backend/src/main/java/com/cnpm/clothingstore/controller/WarehouseEmployeeDirectoryController.java` to `backend/src/main/java/com/cnpm/clothingstore/warehouse/controller/WarehouseEmployeeDirectoryController.java`
- Create: `backend/src/main/java/com/cnpm/clothingstore/workforce/dto/EmployeeDirectoryOption.java`
- Create: `backend/src/main/java/com/cnpm/clothingstore/workforce/service/WorkforceEmployeeDirectory.java`
- Modify: `backend/src/main/java/com/cnpm/clothingstore/workforce/service/ManagerEmployeeService.java`
- Modify: `backend/src/main/java/com/cnpm/clothingstore/warehouse/controller/WarehouseEmployeeDirectoryController.java` after move: inject `WorkforceEmployeeDirectory` and map its options to `WarehouseEmployeeOptionDto`.

**Interfaces:**
- Consumes: Task 2's `workforce.service.ManagerEmployeeService` and shared `EmployeeProfileRepository.findActiveWarehouseEmployees()`.
- Produces: `WorkforceEmployeeDirectory.activeWarehouseEmployees()` returning `List<EmployeeDirectoryOption>`, where the record fields are `Long id`, `String fullName`, and `String employeeCode`.

- [ ] **Step 1: Add `EmployeeDirectoryOption` and `WorkforceEmployeeDirectory`.** The query maps the existing repository results to the record without changing filtering or ordering.
- [ ] **Step 2: Remove `listActiveWarehouseEmployeeOptions()` and its warehouse DTO dependency from `ManagerEmployeeService`.** Do not change its other employee-management operations.
- [ ] **Step 3: Move `WarehouseEmployeeDirectoryController` to `warehouse.controller` and map workforce options to the existing `WarehouseEmployeeOptionDto`.** Preserve `GET /api/manager/warehouse/employees` and response fields.
- [ ] **Step 4: Compile production and test sources without running tests.**

Run from `backend/`: `mvn -DskipTests test-compile`

Expected: `BUILD SUCCESS`; test execution is skipped.

- [ ] **Step 5: Commit the workforce/warehouse seam.**

```bash
git add -A -- backend/src/main/java/com/cnpm/clothingstore/controller/WarehouseEmployeeDirectoryController.java backend/src/main/java/com/cnpm/clothingstore/warehouse/controller/WarehouseEmployeeDirectoryController.java backend/src/main/java/com/cnpm/clothingstore/workforce/dto/EmployeeDirectoryOption.java backend/src/main/java/com/cnpm/clothingstore/workforce/service/WorkforceEmployeeDirectory.java backend/src/main/java/com/cnpm/clothingstore/workforce/service/ManagerEmployeeService.java
git commit -m "refactor: isolate warehouse employee directory"
```

### Task 4: Update package documentation and final checks

**Files:**
- Modify: `backend/README.md` package structure section.

**Interfaces:**
- Consumes: Final package layout produced by Tasks 1–3.
- Produces: README structure that documents `reporting`, `workforce`, and the initial `warehouse.controller` slice while identifying shared entity/repository packages.

- [ ] **Step 1: Update the package tree in `backend/README.md`.** Keep run/configuration and endpoint documentation unchanged.
- [ ] **Step 2: Review the full diff for unchanged routes, response field names, and shared persistence paths.** Run `git diff --check` and confirm no entity/repository paths moved with `git diff --name-status`.
- [ ] **Step 3: Run the final compile-only verification.**

Run from `backend/`: `mvn -DskipTests test-compile`

Expected: `BUILD SUCCESS`; test execution is skipped.

- [ ] **Step 4: Commit the package documentation.**

```bash
git add backend/README.md
git commit -m "docs: describe backend feature packages"
```
