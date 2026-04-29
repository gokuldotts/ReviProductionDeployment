@IsTest
public class NumberToWordsFlowTest {

    @IsTest
    static void testSingleValue() {

        // Prepare input
        NumberToWordsFlow.Input inp = new NumberToWordsFlow.Input();
        inp.numberValue = 1250;

        List<NumberToWordsFlow.Input> inputs = new List<NumberToWordsFlow.Input>{ inp };

        Test.startTest();
        List<NumberToWordsFlow.Output> results = NumberToWordsFlow.convert(inputs);
        Test.stopTest();

        // Assertions
        System.assertEquals(1, results.size(), 'One result expected');
        System.assertNotEquals(null, results[0].amountInWords, 'Output should not be null');
        System.assertEquals('One Thousand Two Hundred Fifty', results[0].amountInWords);
    }


    @IsTest
    static void testZeroValue() {

        NumberToWordsFlow.Input inp = new NumberToWordsFlow.Input();
        inp.numberValue = 0;

        List<NumberToWordsFlow.Input> inputs = new List<NumberToWordsFlow.Input>{ inp };

        Test.startTest();
        List<NumberToWordsFlow.Output> results = NumberToWordsFlow.convert(inputs);
        Test.stopTest();

        System.assertEquals('Zero', results[0].amountInWords);
    }


    @IsTest
    static void testMultipleInputs() {

        NumberToWordsFlow.Input inp1 = new NumberToWordsFlow.Input();
        inp1.numberValue = 10;

        NumberToWordsFlow.Input inp2 = new NumberToWordsFlow.Input();
        inp2.numberValue = 999;

        List<NumberToWordsFlow.Input> inputs = new List<NumberToWordsFlow.Input>{ inp1, inp2 };

        Test.startTest();
        List<NumberToWordsFlow.Output> results = NumberToWordsFlow.convert(inputs);
        Test.stopTest();

        System.assertEquals(2, results.size(), 'Two results expected');
        System.assertEquals('Ten', results[0].amountInWords);
        System.assertEquals('Nine Hundred Ninety Nine', results[1].amountInWords);
    }


    @IsTest
    static void testLargeNumber() {

        NumberToWordsFlow.Input inp = new NumberToWordsFlow.Input();
        inp.numberValue = 1000000;

        List<NumberToWordsFlow.Input> inputs = new List<NumberToWordsFlow.Input>{ inp };

        Test.startTest();
        List<NumberToWordsFlow.Output> results = NumberToWordsFlow.convert(inputs);
        Test.stopTest();

        System.assertEquals('One Million', results[0].amountInWords);
    }
}