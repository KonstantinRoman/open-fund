// SPDX-License-Identifier: MIT

pragma solidity ^0.8.34;

import "./Base.t.sol";
import "../src/Goal.sol";

contract RefundFlowGoal is Base{

	function test_Refund_RevertsBeforeDeadline() public {
    Goal g = _createGoal(alice, "Early");
    _deposit(g, bob, 0.5 ether);

    vm.prank(bob);
    vm.expectRevert("Too early");
    g.refund();
  }

	
	function test_Refund_ReturnsContribution() public {
		Goal g = _createGoal(alice, "Refundable");
    _deposit(g, bob, 0.6 ether);
    _deposit(g, carol, 0.2 ether);

    vm.warp(deadline + 1);

    uint256 bobBefore = bob.balance;
    vm.prank(bob);
    g.refund();

    assertEq(bob.balance, bobBefore + 0.6 ether);
    assertEq(g.contributions(bob), 0);
    assertEq(g.currentAmount(), 0.2 ether);
	}

	function test_Refund_RevertsOnDoubleRefund() public {
    Goal g = _createGoal(alice, "Double");
    _deposit(g, bob, 0.5 ether);
    vm.warp(deadline + 1);

    vm.prank(bob);
    g.refund();

    vm.prank(bob);
    vm.expectRevert("No contribution");
    g.refund();
  }

	function test_Refund_RevertsIfNoContribution() public {
    Goal g = _createGoal(alice, "NoContrib");
  	vm.warp(deadline + 1);

    vm.prank(bob);
    vm.expectRevert("No contribution");
    g.refund();
  }
	
	function test_Refund_RevertsAfterCompleted() public {
		Goal g = _createGoal(alice, "NoContrib");
		_deposit(g, bob, TARGET);
		vm.warp(deadline + 1);

		vm.prank(bob);
		vm.expectRevert("Not refundable");
		g.refund();
	}

}