package com.rmyndharis.openwa.model;

import java.util.List;

/** Native catalog mutation; omit imagesBase64 (null) to keep existing photos or supply the full replacement set. */
public record UpdateCatalogProductRequest(String name, double price, String currency, List<String> imagesBase64,
        String description, String retailerId, String url) {}
