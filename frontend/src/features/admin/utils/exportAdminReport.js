function escapeXml(value) {
  return String(value ?? '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&apos;');
}

function cell(value, type = 'String', styleId = '') {
  const styleAttr = styleId ? ` ss:StyleID="${styleId}"` : '';
  if (type === 'Number') {
    const num = Number(value);
    const safeNum = Number.isFinite(num) ? num : 0;
    return `<Cell${styleAttr}><Data ss:Type="Number">${safeNum}</Data></Cell>`;
  }
  return `<Cell${styleAttr}><Data ss:Type="String">${escapeXml(value)}</Data></Cell>`;
}

function row(cells) {
  return `<Row>${cells.join('')}</Row>`;
}

function worksheet(name, rows) {
  const safeName = escapeXml(name).slice(0, 31);
  return `<Worksheet ss:Name="${safeName}"><Table>${rows.join('')}</Table></Worksheet>`;
}

export function exportAdminReportToExcel({
  year,
  periodMode,
  detailPeriodLabel,
  reportData,
  matrixData,
}) {
  const modeLabel =
    periodMode === 'month' ? 'Theo tháng' : periodMode === 'year' ? 'Theo 4 năm' : 'Theo quý';
  const periodText = detailPeriodLabel || `Năm ${year}`;
  const columns = matrixData?.columns?.length
    ? matrixData.columns
    : periodMode === 'month'
      ? Array.from({ length: 12 }, (_, i) => `T${i + 1}`)
      : periodMode === 'year'
        ? [String(year - 3), String(year - 2), String(year - 1), String(year)]
        : ['Q1', 'Q2', 'Q3', 'Q4'];

  const summary = reportData?.summary || {};
  const overviewRows = [
    row([
      cell(
        `BÁO CÁO THỐNG KÊ ADMIN - ${periodText.toUpperCase()} (${modeLabel.toUpperCase()})`,
        'String',
        'Title',
      ),
    ]),
    row([]),
    row([cell('Chỉ tiêu', 'String', 'Header'), cell('Giá trị', 'String', 'Header')]),
    row([cell('Tổng thu (VND)'), cell(summary.totalIncome || 0, 'Number', 'Money')]),
    row([cell('Tổng chi nhập kho (VND)'), cell(summary.totalExpense || 0, 'Number', 'Money')]),
    row([cell('Chênh lệch thu - chi (VND)'), cell(summary.netBalance || 0, 'Number', 'Money')]),
    row([cell('Số đơn đã thu tiền'), cell(summary.paidOrdersCount || 0, 'Number')]),
    row([cell('Số phiếu nhập hàng'), cell(summary.stockReceiptsCount || 0, 'Number')]),
    row([cell('Số phiếu nhập nguyên liệu'), cell(summary.rawMaterialReceiptsCount || 0, 'Number')]),
  ];

  const finance = matrixData?.finance;
  const financeRows = [
    row([cell(`MA TRẬN THU - CHI - CHÊNH LỆCH (${modeLabel} - ${year})`, 'String', 'Title')]),
    row([]),
    row([
      cell('Hạng mục', 'String', 'Header'),
      ...columns.map((col) => cell(col, 'String', 'Header')),
      cell('Tổng cộng', 'String', 'Header'),
    ]),
    row([
      cell('Tổng thu (VND)'),
      ...(finance?.income || columns.map(() => 0)).map((v) => cell(v, 'Number', 'Money')),
      cell(finance?.totalIncome || 0, 'Number', 'Money'),
    ]),
    row([
      cell('Tổng chi (VND)'),
      ...(finance?.expense || columns.map(() => 0)).map((v) => cell(v, 'Number', 'Money')),
      cell(finance?.totalExpense || 0, 'Number', 'Money'),
    ]),
    row([
      cell('Chênh lệch thu chi (VND)'),
      ...(finance?.profit || columns.map(() => 0)).map((v) => cell(v, 'Number', 'Money')),
      cell(finance?.totalProfit || 0, 'Number', 'Money'),
    ]),
  ];

  const productRows = [
    row([cell(`DOANH THU & SỐ LƯỢNG SẢN PHẨM (${modeLabel} - ${year})`, 'String', 'Title')]),
    row([]),
    row([
      cell('Sản phẩm', 'String', 'Header'),
      cell('Danh mục', 'String', 'Header'),
      ...columns.flatMap((col) => [
        cell(`${col} - Doanh thu`, 'String', 'Header'),
        cell(`${col} - SL`, 'String', 'Header'),
      ]),
      cell('Tổng doanh thu', 'String', 'Header'),
      cell('Tổng SL', 'String', 'Header'),
    ]),
    ...(matrixData?.products || []).map((item) =>
      row([
        cell(item.name || ''),
        cell(item.subLabel || ''),
        ...columns.flatMap((_, idx) => [
          cell(item.amounts?.[idx] || 0, 'Number', 'Money'),
          cell(item.counts?.[idx] || 0, 'Number'),
        ]),
        cell(item.totalAmount || 0, 'Number', 'Money'),
        cell(item.totalCount || 0, 'Number'),
      ]),
    ),
  ];

  const customerRows = [
    row([cell(`KHÁCH HÀNG MUA NHIỀU - ${periodText.toUpperCase()}`, 'String', 'Title')]),
    row([]),
    row([
      cell('Họ tên', 'String', 'Header'),
      cell('Email', 'String', 'Header'),
      ...columns.flatMap((col) => [
        cell(`${col} - Tổng mua`, 'String', 'Header'),
        cell(`${col} - Số đơn`, 'String', 'Header'),
      ]),
      cell('Tổng chi tiêu (VND)', 'String', 'Header'),
      cell('Tổng số đơn', 'String', 'Header'),
    ]),
    ...(matrixData?.customers || []).map((customer) =>
      row([
        cell(customer.name || ''),
        cell(customer.subLabel || ''),
        ...columns.flatMap((_, idx) => [
          cell(customer.amounts?.[idx] || 0, 'Number', 'Money'),
          cell(customer.counts?.[idx] || 0, 'Number'),
        ]),
        cell(customer.totalAmount || 0, 'Number', 'Money'),
        cell(customer.totalCount || 0, 'Number'),
      ]),
    ),
  ];

  const employeeRows = [
    row([cell(`CHI PHÍ NHẬP KHO THEO NHÂN VIÊN (${modeLabel} - ${year})`, 'String', 'Title')]),
    row([]),
    row([
      cell('Nhân viên', 'String', 'Header'),
      cell('Email', 'String', 'Header'),
      ...columns.flatMap((col) => [
        cell(`${col} - Chi phí`, 'String', 'Header'),
        cell(`${col} - Số phiếu`, 'String', 'Header'),
      ]),
      cell('Tổng chi phí', 'String', 'Header'),
      cell('Tổng số phiếu', 'String', 'Header'),
    ]),
    ...(matrixData?.employees || []).map((emp) =>
      row([
        cell(emp.name || ''),
        cell(emp.subLabel || ''),
        ...columns.flatMap((_, idx) => [
          cell(emp.amounts?.[idx] || 0, 'Number', 'Money'),
          cell(emp.counts?.[idx] || 0, 'Number'),
        ]),
        cell(emp.totalAmount || 0, 'Number', 'Money'),
        cell(emp.totalCount || 0, 'Number'),
      ]),
    ),
  ];

  const xml = `<?xml version="1.0" encoding="UTF-8"?>
<?mso-application progid="Excel.Sheet"?>
<Workbook xmlns="urn:schemas-microsoft-com:office:spreadsheet"
 xmlns:ss="urn:schemas-microsoft-com:office:spreadsheet">
  <Styles>
    <Style ss:ID="Title">
      <Font ss:Bold="1" ss:Size="13"/>
    </Style>
    <Style ss:ID="Header">
      <Font ss:Bold="1" ss:Color="#FFFFFF"/>
      <Interior ss:Color="#1E293B" ss:Pattern="Solid"/>
    </Style>
    <Style ss:ID="Money">
      <NumberFormat ss:Format="#,##0"/>
    </Style>
  </Styles>
  ${worksheet('TongQuanThuChi', overviewRows)}
  ${worksheet('MaTranThuChi', financeRows)}
  ${worksheet('SanPham', productRows)}
  ${worksheet('KhachHang', customerRows)}
  ${worksheet('NhanVien', employeeRows)}
</Workbook>`;

  const blob = new Blob(['\ufeff', xml], { type: 'application/vnd.ms-excel;charset=utf-8;' });
  const url = URL.createObjectURL(blob);
  const link = document.createElement('a');
  link.href = url;
  link.download = `bao-cao-thong-ke-admin-${year}-${periodMode}.xls`;
  document.body.appendChild(link);
  link.click();
  document.body.removeChild(link);
  URL.revokeObjectURL(url);
}
