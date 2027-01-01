package com.rmyndharis.openwa.resources;

import static com.rmyndharis.openwa.http.Http.encodeSegment;

import com.rmyndharis.openwa.OpenWAClient;
import com.rmyndharis.openwa.http.HttpMethod;
import com.rmyndharis.openwa.model.CatalogInfo;
import com.rmyndharis.openwa.model.CatalogCollection;
import com.rmyndharis.openwa.model.CreateCatalogCollectionRequest;
import com.rmyndharis.openwa.model.RenameCatalogCollectionRequest;
import java.util.List;
import com.rmyndharis.openwa.model.CreateCatalogProductRequest;
import com.rmyndharis.openwa.model.UpdateCatalogProductRequest;
import com.rmyndharis.openwa.model.CatalogProduct;
import com.rmyndharis.openwa.model.CatalogProductsQuery;
import com.rmyndharis.openwa.model.PaginatedProducts;
import com.rmyndharis.openwa.model.ProductMessageResponse;
import com.rmyndharis.openwa.model.SendProductRequest;

/**
 * Catalog resource — WhatsApp Business catalog, products, and product sends.
 *
 * <p>The catalog controller is mounted under the session root, so catalog reads are
 * {@code /catalog...} while product sends share the messages namespace
 * ({@code /messages/send-product}). Write operations
 * require an OPERATOR-level key.
 */
public final class CatalogResource {
    private final OpenWAClient client;

    public CatalogResource(OpenWAClient client) {
        this.client = client;
    }

    /**
     * Get the business catalog info, or {@code null} when the account has no catalog. Baileys only;
     * whatsapp-web.js answers {@code 501}.
     */
    public CatalogInfo info(String sessionId) {
        return client.request(
            HttpMethod.GET, "/api/sessions/" + encodeSegment(sessionId) + "/catalog", null, null, CatalogInfo.class);
    }

    public List<CatalogCollection> collections(String sessionId) {
        return client.requestList(HttpMethod.GET, "/api/sessions/" + encodeSegment(sessionId) + "/catalog/collections", null, null, CatalogCollection.class);
    }

    public CatalogCollection createCollection(String sessionId, CreateCatalogCollectionRequest body) {
        return client.request(HttpMethod.POST, "/api/sessions/" + encodeSegment(sessionId) + "/catalog/collections", null, body, CatalogCollection.class);
    }

    public CatalogCollection renameCollection(String sessionId, String collectionId, RenameCatalogCollectionRequest body) {
        return client.request(HttpMethod.PUT, "/api/sessions/" + encodeSegment(sessionId) + "/catalog/collections/" + encodeSegment(collectionId), null, body, CatalogCollection.class);
    }

    public void deleteCollection(String sessionId, String collectionId) {
        client.requestVoid(HttpMethod.DELETE, "/api/sessions/" + encodeSegment(sessionId) + "/catalog/collections/" + encodeSegment(collectionId), null, null);
    }

    /**
     * List catalog products. Returns a {@code { products, pagination }} page. Baileys only;
     * whatsapp-web.js answers {@code 501}.
     */
    public PaginatedProducts products(String sessionId, CatalogProductsQuery query) {
        return client.request(
            HttpMethod.GET,
            "/api/sessions/" + encodeSegment(sessionId) + "/catalog/products",
            query,
            null,
            PaginatedProducts.class);
    }

    /**
     * Get a single product by id, or {@code null} when no product in the catalog carries that id.
     * Baileys only; whatsapp-web.js answers {@code 501}.
     */
    public CatalogProduct product(String sessionId, String productId) {
        return client.request(
            HttpMethod.GET,
            "/api/sessions/" + encodeSegment(sessionId) + "/catalog/products/" + encodeSegment(productId),
            null,
            null,
            CatalogProduct.class);
    }

    public CatalogProduct createProduct(String sessionId, CreateCatalogProductRequest body) {
        return client.request(HttpMethod.POST, "/api/sessions/" + encodeSegment(sessionId) + "/catalog/products", null, body, CatalogProduct.class);
    }

    public CatalogProduct updateProduct(String sessionId, String productId, UpdateCatalogProductRequest body) {
        return client.request(HttpMethod.PUT, "/api/sessions/" + encodeSegment(sessionId) + "/catalog/products/" + encodeSegment(productId), null, body, CatalogProduct.class);
    }

    public void deleteProduct(String sessionId, String productId) {
        client.requestVoid(HttpMethod.DELETE, "/api/sessions/" + encodeSegment(sessionId) + "/catalog/products/" + encodeSegment(productId), null, null);
    }

    /**
     * Send a product message. Requires an OPERATOR-level key. Shares the messages path. Baileys only;
     * whatsapp-web.js answers {@code 501}.
     */
    public ProductMessageResponse sendProduct(String sessionId, SendProductRequest body) {
        return client.request(
            HttpMethod.POST,
            "/api/sessions/" + encodeSegment(sessionId) + "/messages/send-product",
            null,
            body,
            ProductMessageResponse.class);
    }
}
