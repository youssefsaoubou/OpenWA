package com.rmyndharis.openwa.model;

import java.util.List;

public record CreateCatalogCollectionRequest(String name, List<String> productIds) {}
