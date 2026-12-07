package com.cnpm.clothingstore.warehouse.controller;

import com.cnpm.clothingstore.dto.warehouse.WarehouseEmployeeOptionDto;
import com.cnpm.clothingstore.workforce.dto.EmployeeDirectoryOption;
import com.cnpm.clothingstore.workforce.service.WorkforceEmployeeDirectory;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@RestController
@RequestMapping("/api/manager/warehouse/employees")
public class WarehouseEmployeeDirectoryController {
    private final WorkforceEmployeeDirectory employees;

    public WarehouseEmployeeDirectoryController(WorkforceEmployeeDirectory employees) {
        this.employees = employees;
    }

    @GetMapping
    public List<WarehouseEmployeeOptionDto> listActiveWarehouseEmployees() {
        return employees.activeWarehouseEmployees().stream()
                .map(WarehouseEmployeeDirectoryController::toWarehouseOption)
                .toList();
    }

    private static WarehouseEmployeeOptionDto toWarehouseOption(EmployeeDirectoryOption option) {
        return new WarehouseEmployeeOptionDto(
                option.id(), option.fullName(), option.employeeCode());
    }
}
