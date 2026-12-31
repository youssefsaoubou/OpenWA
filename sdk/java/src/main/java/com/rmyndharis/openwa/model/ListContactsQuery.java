package com.rmyndharis.openwa.model;

/** Query parameters for listing contacts. Null fields are omitted from the query string. */
public record ListContactsQuery(Integer limit, Integer offset, String search, String filter, Boolean fresh) {
    public ListContactsQuery(Integer limit, Integer offset) {
        this(limit, offset, null, null, null);
    }

    public static Builder builder() {
        return new Builder();
    }

    public static final class Builder {
        private Integer limit;
        private Integer offset;
        private String search;
        private String filter;
        private Boolean fresh;

        public Builder limit(Integer v) {
            this.limit = v;
            return this;
        }

        public Builder offset(Integer v) {
            this.offset = v;
            return this;
        }

        public Builder search(String v) {
            this.search = v;
            return this;
        }

        public Builder filter(String v) {
            this.filter = v;
            return this;
        }

        public Builder fresh(Boolean v) {
            this.fresh = v;
            return this;
        }

        public ListContactsQuery build() {
            return new ListContactsQuery(limit, offset, search, filter, fresh);
        }
    }
}
