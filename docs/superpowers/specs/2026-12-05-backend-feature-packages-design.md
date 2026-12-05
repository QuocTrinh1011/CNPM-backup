# Thiết kế package backend theo nghiệp vụ

## Mục tiêu

Tổ chức backend theo module nghiệp vụ để mã của một luồng dễ tìm và thay đổi cục bộ hơn. Đợt đầu tập trung vào báo cáo và workforce, nơi package hiện tại cho thấy trách nhiệm đã giao nhau.

## Phạm vi và ràng buộc

- Giữ backend là một ứng dụng Spring Boot dùng chung database PostgreSQL.
- Giữ nguyên URL, HTTP method, quyền truy cập, cấu trúc JSON, quy tắc nghiệp vụ và schema database.
- Không thêm module Maven, dịch vụ triển khai riêng, dependency hoặc migration.
- Đợt này chỉ chuyển package và làm rõ một interface truy vấn giữa workforce với endpoint danh sách nhân viên kho.
- Không tổ chức lại catalog, order, promotion, payment hoặc toàn bộ warehouse trong đợt đầu.

## Cấu trúc đích cho đợt đầu

```text
com.cnpm.clothingstore
├── reporting
│   ├── controller
│   └── service
├── workforce
│   ├── controller
│   ├── dto
│   ├── service
│   └── payroll
├── warehouse
│   └── controller   # chỉ endpoint danh sách nhân viên kho trong đợt đầu
├── controller       # controller của các feature chưa chuyển
├── dto              # hợp đồng dùng chung hoặc feature chưa chuyển
├── entity           # JPA entities, giữ chung trong giai đoạn này
├── repository       # Spring Data repositories, giữ chung trong giai đoạn này
├── service          # nghiệp vụ của các feature chưa chuyển
├── config
├── exception
└── security
```

`reporting` sở hữu `AdminReportsController`, `ManagerReportsController`, `ManagerReportsService` và `ProductsYearlyReportService`. `ManagerReportsService` giữ nguyên các truy vấn và kiểu kết quả hiện tại trong đợt này để giới hạn thay đổi vào package ownership.

`workforce` sở hữu `ManagerEmployeeController`, `EmployeeSelfProfileController`, `EmployeeAttendanceController`, `EmployeeLeaveController`, `EmployeePayrollController`, `EmployeeReportController` trong `workforce.controller`; các service nghiệp vụ tương ứng trong `workforce.service`; DTO HR trong `workforce.dto.hr`; `PayrollCalculator` và helper trong `workforce.payroll`. `EmployeeAccessService` chuyển vào workforce vì nó xác thực phạm vi hồ sơ cá nhân của nhân viên và được dùng bởi các luồng HR. `ManagerAuthService` cùng cấu hình bảo mật tiếp tục ở package hiện tại.

## Interface giữa workforce và warehouse

`WarehouseEmployeeDirectoryController` chuyển sang `warehouse.controller` và không gọi `ManagerEmployeeService` để lấy danh sách nhân viên. Workforce cung cấp `workforce.service.WorkforceEmployeeDirectory.activeWarehouseEmployees()`, trả về `List<workforce.dto.EmployeeDirectoryOption>`. Record này có các trường `Long id`, `String fullName`, `String employeeCode`; controller giữ trách nhiệm chuyển chúng thành `WarehouseEmployeeOptionDto`.

`WorkforceEmployeeDirectory` dùng `EmployeeProfileRepository.findActiveWarehouseEmployees()` hiện có. Endpoint vẫn là `GET /api/manager/warehouse/employees`, với cùng cấu trúc JSON, cùng lọc nhân viên `EMPLOYEE` đang hoạt động, chưa khóa hoặc xóa mềm, cùng thứ tự theo tên rồi employee ID; không thêm quyền truy cập mới.

## Persistence dùng chung

Các entity và repository về nhân viên/payroll vẫn ở package hiện tại. `EmployeeProfile` và repository liên quan được warehouse, auth và các luồng nghiệp vụ khác tham chiếu trực tiếp; chuyển chúng trong cùng đợt sẽ buộc phải thiết kế thêm interface persistence giữa nhiều module. Đây là phần để đánh giá sau khi các feature package đầu tiên ổn định.

## Hành vi và lỗi

Việc chuyển package không đổi các phản hồi HTTP, validation, transaction, lỗi nghiệp vụ, xử lý audit hoặc cách đọc/ghi database. Truy vấn danh sách nhân viên kho dùng lại repository hiện có và giữ thứ tự hiện tại.

## Kiểm tra chấp nhận

- Backend biên dịch được sau khi cập nhật package/import ở source và test source.
- Các route và kiểu phản hồi nêu trên giữ nguyên.
- Không có migration hay thay đổi schema.
- Không còn controller warehouse phụ thuộc trực tiếp vào `ManagerEmployeeService`.
- Build compile-only là bước kiểm tra trong phạm vi này; không chạy test suite theo chỉ dẫn hiện hành.
