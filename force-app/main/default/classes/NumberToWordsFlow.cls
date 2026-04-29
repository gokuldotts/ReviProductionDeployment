public with sharing class NumberToWordsFlow {

    public class Input {
        @InvocableVariable(required=true)
        public Long numberValue;
    }

    public class Output {
        @InvocableVariable
        public String amountInWords;
    }

    @InvocableMethod(label='Convert Number to Words')
    public static List<Output> convert(List<Input> inputs) {
        List<Output> results = new List<Output>();

        for (Input inp : inputs) {
            Output out = new Output();
            out.amountInWords = convertNumberToWords(inp.numberValue);
            results.add(out);
        }

        return results;
    }

    private static String convertNumberToWords(Long numVal) {
        if (numVal == 0) return 'Zero';

        List<String> parts = new List<String>();
        Integer scaleIndex = 0;

        while (numVal > 0) {
            Integer threeDigits = Integer.valueOf(Math.mod(numVal, 1000));
            if (threeDigits != 0) {
                String part = convertThreeDigitsToWords(threeDigits);
                if (scales[scaleIndex] != '') part += ' ' + scales[scaleIndex];
                parts.add(part);
            }
            numVal = numVal / 1000;
            scaleIndex++;
        }

        String result = '';
        for (Integer i = parts.size() - 1; i >= 0; i--) {
            result += parts[i] + ' ';
        }
        return result.trim();
    }

    private static String convertThreeDigitsToWords(Integer numVal) {
        List<String> words = new List<String>();

        if (numVal >= 100) {
            words.add(units[numVal/100] + ' Hundred');
            numVal = Math.mod(numVal, 100);
        }

        if (numVal >= 20) {
            words.add(tens[numVal/10]);
            numVal = Math.mod(numVal, 10);
        } else if (numVal >= 10) {
            words.add(teens[numVal-10]);
            numVal = 0;
        }

        if (numVal > 0) {
            words.add(units[numVal]);
        }

        return String.join(words, ' ');
    }

    private static final List<String> units = new List<String>{
        '', 'One','Two','Three','Four','Five','Six','Seven','Eight','Nine'
    };
    private static final List<String> teens = new List<String>{
        'Ten','Eleven','Twelve','Thirteen','Fourteen','Fifteen','Sixteen','Seventeen','Eighteen','Nineteen'
    };
    private static final List<String> tens = new List<String>{
        '', '', 'Twenty','Thirty','Forty','Fifty','Sixty','Seventy','Eighty','Ninety'
    };
    private static final List<String> scales = new List<String>{
        '', 'Thousand','Million','Billion','Trillion'
    };
}