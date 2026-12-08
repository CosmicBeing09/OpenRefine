
package com.google.refine.util;

import static org.testng.Assert.assertEquals;

import com.fasterxml.jackson.databind.node.ArrayNode;
import org.testng.annotations.DataProvider;
import org.testng.annotations.Test;

public class JSONUtilitiesTest {

    @DataProvider
    public Object[][] intElementCases() throws Exception {
        return new Object[][] {
                { null, 0, 99 },
                { array("[10, 20]"), -1, 99 },
                { array("[10]"), 5, 99 },
                { array("[42]"), 0, 42 },
        };
    }

    @Test(dataProvider = "intElementCases")
    public void testGetIntElement(ArrayNode array, int index, int expected) {
        assertEquals(JSONUtilities.getIntElement(array, index, 99), expected);
    }

    private static ArrayNode array(String json) throws Exception {
        return (ArrayNode) ParsingUtilities.mapper.readTree(json);
    }
}
