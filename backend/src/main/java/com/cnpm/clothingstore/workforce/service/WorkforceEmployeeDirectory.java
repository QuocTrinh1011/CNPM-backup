package com.cnpm.clothingstore.workforce.service;

import com.cnpm.clothingstore.entity.EmployeeProfile;
import com.cnpm.clothingstore.repository.EmployeeProfileRepository;
import com.cnpm.clothingstore.workforce.dto.EmployeeDirectoryOption;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

@Service
public class WorkforceEmployeeDirectory {
    private final EmployeeProfileRepository profiles;

    public WorkforceEmployeeDirectory(EmployeeProfileRepository profiles) {
        this.profiles = profiles;
    }

    @Transactional(readOnly = true)
    public List<EmployeeDirectoryOption> activeWarehouseEmployees() {
        return profiles.findActiveWarehouseEmployees().stream()
                .map(WorkforceEmployeeDirectory::toOption)
                .toList();
    }

    private static EmployeeDirectoryOption toOption(EmployeeProfile profile) {
        return new EmployeeDirectoryOption(
                profile.getEmployeeId(),
                profile.getAccount().getFullName(),
                profile.getEmployeeCode());
    }
}
