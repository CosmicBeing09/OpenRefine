/*

Copyright 2010, Google Inc.
All rights reserved.

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are
met:

    * Redistributions of source code must retain the above copyright
notice, this list of conditions and the following disclaimer.
    * Redistributions in binary form must reproduce the above
copyright notice, this list of conditions and the following disclaimer
in the documentation and/or other materials provided with the
distribution.
    * Neither the name of Google Inc. nor the names of its
contributors may be used to endorse or promote products derived from
this software without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS
"AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT
LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR
A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT
OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,
SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT
LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE,           
DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY           
THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
(INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

*/

package com.google.refine.exporters;

import java.io.IOException;
import java.io.Writer;
import java.util.Properties;

import com.fasterxml.jackson.annotation.JsonProperty;
import com.fasterxml.jackson.core.JsonProcessingException;
import org.jspecify.annotations.NonNull;

import com.google.refine.browsing.Engine;
import com.google.refine.browsing.Engine.Mode;
import com.google.refine.browsing.FilteredRecords;
import com.google.refine.browsing.FilteredRows;
import com.google.refine.browsing.RecordVisitor;
import com.google.refine.browsing.RowVisitor;
import com.google.refine.expr.ParsingException;
import com.google.refine.model.Project;
import com.google.refine.sorting.SortingConfig;
import com.google.refine.sorting.SortingRecordVisitor;
import com.google.refine.sorting.SortingRowVisitor;
import com.google.refine.templating.Parser;
import com.google.refine.templating.Template;
import com.google.refine.util.ParsingUtilities;

public class TemplatingExporter implements WriterExporter {

    @Override
    public String getContentType() {
        return "text/plain";
    }

    protected static class TemplateConfig {

        @JsonProperty("template")
        protected String template;
        @JsonProperty("prefix")
        protected String prefix;
        @JsonProperty("suffix")
        protected String suffix;
        @JsonProperty("separator")
        protected String separator;

        protected TemplateConfig(
                String template, String prefix,
                String suffix, String separator) {
            this.template = template;
            this.prefix = prefix;
            this.suffix = suffix;
            this.separator = separator;
        }
    }

    @Override
    public void export(Project project, Properties options, Engine engine, Writer writer) throws IOException {
        int limit = parseLimit(options);

        String sortingJson = options.getProperty("sorting");

        String templateString = options.getProperty("template");
        String prefixString = options.getProperty("prefix");
        String suffixString = options.getProperty("suffix");
        String separatorString = options.getProperty("separator");

        Template template = buildTemplate(templateString, prefixString, suffixString, separatorString);

        if (!"true".equals(options.getProperty("preview"))) {
            saveTemplatePreferences(project, templateString, prefixString, suffixString, separatorString);
        }

        if (engine.getMode() == Mode.RowBased) {
            exportRows(project, engine, writer, template, limit, sortingJson);
        } else {
            exportRecords(project, engine, writer, template, limit, sortingJson);
        }
    }

    private int parseLimit(Properties options) {
        String limitString = options.getProperty("limit");
        int limit = limitString != null ? Integer.parseInt(limitString) : -1;
        return limit;
    }

    private @NonNull Template buildTemplate(String templateString, String prefixString, String suffixString, String separatorString) throws IOException {
        Template template;
        try {
            template = Parser.parse(templateString);
        } catch (ParsingException e) {
            throw new IOException("Missing or bad template", e);
        }

        template.setPrefix(prefixString);
        template.setSuffix(suffixString);
        template.setSeparator(separatorString);
        return template;
    }

    private void saveTemplatePreferences(Project project, String templateString, String prefixString, String suffixString, String separatorString) throws JsonProcessingException {
        TemplateConfig config = new TemplateConfig(templateString, prefixString,
                suffixString, separatorString);
        project.getMetadata().getPreferenceStore().put("exporters.templating.template",
                ParsingUtilities.defaultWriter.writeValueAsString(config));
    }

    private void exportRows(Project project, Engine engine, Writer writer, Template template, int limit, String sortingJson) throws IOException {
        FilteredRows filteredRows = engine.getAllFilteredRows();
        RowVisitor visitor = template.getRowVisitor(writer, limit);

        visitor = withRowSorting(project, sortingJson, visitor);

        filteredRows.accept(project, visitor);
    }

    private void exportRecords(Project project, Engine engine, Writer writer, Template template, int limit, String sortingJson) throws IOException {
        FilteredRecords filteredRecords = engine.getFilteredRecords();
        RecordVisitor visitor = template.getRecordVisitor(writer, limit);

        visitor = withRecordSorting(project, sortingJson, visitor);

        filteredRecords.accept(project, visitor);
    }

    private RowVisitor withRowSorting(Project project, String sortingJson, RowVisitor visitor) throws IOException {
        if (sortingJson != null) {
            SortingConfig sorting = SortingConfig.reconstruct(sortingJson);
            SortingRowVisitor srv = new SortingRowVisitor(visitor);
            srv.initializeFromConfig(project, sorting);

            if (srv.hasCriteria()) {
                visitor = srv;
            }
        }
        return visitor;
    }

    private RecordVisitor withRecordSorting(Project project, String sortingJson, RecordVisitor visitor) throws IOException {
        if (sortingJson != null) {
            SortingConfig sorting = SortingConfig.reconstruct(sortingJson);
            SortingRecordVisitor srv = new SortingRecordVisitor(visitor);
            srv.initializeFromConfig(project, sorting);

            if (srv.hasCriteria()) {
                visitor = srv;
            }
        }
        return visitor;
    }

}
