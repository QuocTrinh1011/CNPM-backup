// @vitest-environment jsdom
import React from 'react';
import { expect, it } from 'vitest';
import { render } from '@testing-library/react';
import { Table } from './ManagerComponents';

it('applies responsive labels to cells nested inside a Fragment', () => {
  const { container } = render(
    <Table headers={['Ngày', 'Giờ thường', 'Trạng thái']}>
      <tr>
        <td>2026-12-02</td>
        <>
          <td>8</td>
          <td>Đã chấm công</td>
        </>
      </tr>
    </Table>,
  );

  expect(
    Array.from(container.querySelectorAll('tbody td'), (cell) => cell.getAttribute('data-label')),
  ).toEqual(['Ngày', 'Giờ thường', 'Trạng thái']);
});
