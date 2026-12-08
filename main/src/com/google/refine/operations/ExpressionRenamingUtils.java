/*******************************************************************************
 * Copyright (C) 2026, OpenRefine contributors
 * All rights reserved.
 *
 * Redistribution and use in source and binary forms, with or without
 * modification, are permitted provided that the following conditions are met:
 *
 * 1. Redistributions of source code must retain the above copyright notice,
 *    this list of conditions and the following disclaimer.
 *
 * 2. Redistributions in binary form must reproduce the above copyright notice,
 *    this list of conditions and the following disclaimer in the documentation
 *    and/or other materials provided with the distribution.
 *
 * THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
 * AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
 * IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE
 * ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE
 * LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR
 * CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF
 * SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS
 * INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN
 * CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE)
 * ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE
 * POSSIBILITY OF SUCH DAMAGE.
 ******************************************************************************/

package com.google.refine.operations;

import java.util.Map;
import java.util.Optional;
import java.util.Set;

import com.google.refine.expr.Evaluable;
import com.google.refine.expr.MetaParser;
import com.google.refine.expr.ParsingException;
import com.google.refine.util.NotImplementedException;

public final class ExpressionRenamingUtils {

    private ExpressionRenamingUtils() {
    }

    /**
     * Renames the column dependencies of an expression, leaving its source untouched unless a column other than the
     * base column is actually renamed.
     *
     * @return the (possibly) renamed expression, or empty if the expression could not be parsed or renamed
     */
    public static Optional<String> renameExpressionIfNeeded(
            String expression,
            String baseColumnName,
            Map<String, String> newColumnNames) {
        try {
            Evaluable evaluable = MetaParser.parse(expression);
            Optional<Set<String>> dependencies = evaluable.getColumnDependencies(Optional.of(baseColumnName));
            boolean needsRename = dependencies.isPresent() && dependencies.get().stream()
                    .anyMatch(column -> !column.equals(baseColumnName)
                            && !column.equals(newColumnNames.getOrDefault(column, column)));
            if (!needsRename) {
                return Optional.of(expression);
            }
            return Optional.of(evaluable.renameColumnDependencies(newColumnNames).getFullSource());
        } catch (ParsingException | NotImplementedException e) {
            return Optional.empty();
        }
    }
}
