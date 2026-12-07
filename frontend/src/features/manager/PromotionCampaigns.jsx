import React from 'react';
import { usePromotionCampaigns } from './promotion-campaigns/usePromotionCampaigns';
import { PromotionCampaignList } from './promotion-campaigns/PromotionCampaignList';
import { PromotionCampaignEditor } from './promotion-campaigns/PromotionCampaignEditor';
import { PromotionCampaignDetails } from './promotion-campaigns/PromotionCampaignDetails';

export default function PromotionCampaigns() {
  const campaignState = usePromotionCampaigns();
  const {
    campaigns,
    setPage,
    totalPages,
    searchText,
    setSearchText,
    search,
    listLoading,
    listError,
    notice,
    products,
    vouchers,
    invoicePresets,
    productPresets,
    optionsLoading,
    optionsError,
    editor,
    setEditor,
    editingId,
    closeEditor,
    formError,
    saving,
    detailId,
    detail,
    detailLoading,
    detailError,
    closeDetail,
    productNames,
    searchCampaigns,
    openCreate,
    openDetail,
    openEdit,
    saveCampaign,
    currentPage,
  } = campaignState;

  return (
    <section className="admin-panel promotion-campaigns">
      <div
        className={`promotion-split-layout${editor ? ' has-editor' : detailId !== null ? ' has-detail' : ''}`}
      >
        <div className="promotion-split-main">
          <PromotionCampaignList
            campaigns={campaigns}
            setPage={setPage}
            totalPages={totalPages}
            searchText={searchText}
            setSearchText={setSearchText}
            search={search}
            listLoading={listLoading}
            listError={listError}
            notice={notice}
            searchCampaigns={searchCampaigns}
            openCreate={openCreate}
            openDetail={openDetail}
            openEdit={openEdit}
            saving={saving}
            currentPage={currentPage}
            selectedCampaignId={editingId ?? detailId}
          />
        </div>
        {editor ? (
          <PromotionCampaignEditor
            editor={editor}
            setEditor={setEditor}
            closeEditor={closeEditor}
            saving={saving}
            optionsLoading={optionsLoading}
            optionsError={optionsError}
            saveCampaign={saveCampaign}
            products={products}
            vouchers={vouchers}
            invoicePresets={invoicePresets}
            productPresets={productPresets}
            productNames={productNames}
            editing={editingId !== null}
            formError={formError}
          />
        ) : (
          detailId !== null && (
            <PromotionCampaignDetails
              detailId={detailId}
              closeDetail={closeDetail}
              detailLoading={detailLoading}
              detailError={detailError}
              detail={detail}
              productNames={productNames}
            />
          )
        )}
      </div>
    </section>
  );
}
