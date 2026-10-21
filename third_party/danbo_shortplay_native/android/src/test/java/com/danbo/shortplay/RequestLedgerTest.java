package com.danbo.shortplay;
import org.junit.Test;
import static org.junit.Assert.*;
public class RequestLedgerTest {
 @Test public void cancelBeforeQueuedCreateCannotResurrect() {
  RequestLedger l=new RequestLedger();assertTrue(l.begin("a"));assertEquals(1,l.pending());
  l.cancel("a");assertFalse(l.activate("a"));l.finish("a");assertEquals(0,l.pending());assertEquals(0,l.active());
 }
 @Test public void atMostTwoIncludingPendingAndClosing() {
  RequestLedger l=new RequestLedger();assertTrue(l.begin("a"));assertTrue(l.activate("a"));l.cancel("a");
  assertTrue(l.begin("b"));assertFalse(l.begin("c"));l.finish("a");l.finish("a");assertTrue(l.begin("c"));assertEquals(2,l.pending());
 }
 @Test public void earlyCancelIsRememberedAndDuplicateRequestRejected() {
  RequestLedger l=new RequestLedger();l.cancel("a");assertFalse(l.begin("a"));assertTrue(l.begin("b"));assertFalse(l.begin("b"));
 }
}
