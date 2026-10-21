## SurveyConfig — ported from src/game/survey/SurveyConfig.js: the three surveys (questions, answers, branching)
## questions: id -> {name, isMultiChoice, isTextQuestion, isFilterNextQuestion, parentQuestionId, answers: index -> {name, icon,
## nextQuestionId, isSubmit, removeQuestionIds}}; SurveyUtils.parseConfig is SurveyData.parseConfig
class_name SurveyConfig
extends RefCounted

const COMPLETE_SURVEY := &"COMPLETE_SURVEY_EVENT"  # SurveyEvent.COMPLETE_SURVEY

const SurveyPiggyBankVoucher := {
	"questions": {
		"1.1": {
			"name": "Bạn đã Đập Heo với voucher khuyến mãi chưa?",
			"isMultiChoice": false,
			"isTextQuestion": false,
			"answers": {
				"1": {
					"name": "Có, tôi đã đập heo với voucher",
					"removeQuestionIds": [
						"1.2"
					]
				},
				"2": {
					"name": "Chưa",
					"removeQuestionIds": [
						"1.1.1",
						"1.1.1.1",
						"1.1.1.2"
					]
				}
			}
		},
		"1.1.1": {
			"name": "Bạn đã sử dụng voucher loại nào?",
			"isMultiChoice": false,
			"isTextQuestion": false,
			"answers": {
				"1": {
					"name": "Vàng",
					"removeQuestionIds": [
						"1.1.1.2"
					]
				},
				"2": {
					"name": "Xanh Lá",
					"removeQuestionIds": [
						"1.1.1.1"
					]
				},
				"3": {
					"name": "Cả 2"
				}
			}
		},
		"1.1.1.1": {
			"name": "Bạn nhận xét voucher vàng như thế nào:",
			"isMultiChoice": false,
			"isTextQuestion": false,
			"answers": {
				"1": {
					"name": "Giá voucher cao, quà không xứng đáng"
				},
				"2": {
					"name": "Giá voucher và quà phù hợp với tôi"
				},
				"3": {
					"name": "Quà chưa phù hợp với tôi"
				}
			}
		},
		"1.1.1.2": {
			"name": "Bạn nhận xét voucher xanh lá như thế nào:",
			"isMultiChoice": false,
			"isTextQuestion": false,
			"answers": {
				"1": {
					"name": "Giá voucher cao, quà không xứng đáng"
				},
				"2": {
					"name": "Giá voucher và quà phù hợp với tôi"
				},
				"3": {
					"name": "Quà chưa phù hợp với tôi"
				}
			}
		},
		"1.2": {
			"name": "Tại sao bạn chưa sử dụng voucher để đập heo?",
			"isMultiChoice": true,
			"isTextQuestion": false,
			"answers": {
				"1": {
					"name": "Voucher giá cao, không đủ điều kiện sử dụng"
				},
				"2": {
					"name": "Quà nhận được từ voucher không phù hợp"
				},
				"3": {
					"name": "Quà nhận được từ voucher không hấp dẫn"
				},
				"4": {
					"name": "Tôi chưa biết đến voucher đập heo"
				}
			}
		},
		"1.3": {
			"name": "Hãy đóng góp ý kiến của bạn để cải thiện voucher hơn:",
			"isTextQuestion": true,
			"isFilterNextQuestion": false
		}
	}
}

const SurveyUserMembership1 := {
	"questions": {
		"1.1": {
			"name": "Lý do bạn thích chơi iCá ZingPlay?",
			"isMultiChoice": false,
			"isTextQuestion": false,
			"isFilterNextQuestion": true,
			"answers": {
				"1": {
					"name": "Game đơn giản, dễ chơi",
					"nextQuestionId": "1.2"
				},
				"2": {
					"name": "Đồ họa đẹp, nhiều loại súng, cá đa dạng",
					"nextQuestionId": "1.2"
				},
				"3": {
					"name": "Sự kiện hấp dẫn, quà phong phú",
					"nextQuestionId": "1.2"
				},
				"4": {
					"name": "Giải trí lúc rảnh, xả stress",
					"nextQuestionId": "1.2"
				},
				"5": {
					"name": "Khác",
					"nextQuestionId": "1.1.1"
				}
			}
		},
		"1.1.1": {
			"name": "Mô tả điều bạn thích:",
			"isTextQuestion": true,
			"isFilterNextQuestion": false,
			"parentQuestionId": "1.1"
		},
		"1.2": {
			"name": "Khoảnh khắc ấn tượng nhất khi chơi game của bạn là gì:",
			"isMultiChoice": false,
			"isTextQuestion": false,
			"isFilterNextQuestion": true,
			"answers": {
				"1": {
					"name": "Quét sạch bằng Cá Hổ/Lươn Điện",
					"nextQuestionId": "1.3"
				},
				"2": {
					"name": "Nhận vàng khủng khi săn Boss",
					"nextQuestionId": "1.3"
				},
				"3": {
					"name": "Chiến thắng trong sự kiện đua TOP",
					"nextQuestionId": "1.3"
				},
				"4": {
					"name": "Khác",
					"nextQuestionId": "1.2.1"
				}
			}
		},
		"1.2.1": {
			"name": "Mô tả khoảnh khắc ấn tượng của bạn:",
			"isTextQuestion": true,
			"isFilterNextQuestion": false,
			"parentQuestionId": "1.2"
		},
		"1.3": {
			"name": " Khi nạp tiền vào game, bạn mong muốn điều gì nhất?",
			"isMultiChoice": false,
			"isTextQuestion": false,
			"isFilterNextQuestion": true,
			"answers": {
				"1": {
					"name": "Thêm nhiều vàng/kim cương",
					"nextQuestionId": "1.4"
				},
				"2": {
					"name": "Nhận gói khuyến mãi nhiều hơn",
					"nextQuestionId": "1.4"
				},
				"3": {
					"name": "Tham gia sự kiện/đua top dễ hơn",
					"nextQuestionId": "1.4"
				},
				"4": {
					"name": "Nhận thêm đặc quyền VIP",
					"nextQuestionId": "1.4"
				},
				"5": {
					"name": "Khác",
					"nextQuestionId": "1.3.1"
				}
			}
		},
		"1.3.1": {
			"name": "Mong muốn của bạn:",
			"isTextQuestion": true,
			"parentQuestionId": "1.3"
		},
		"1.4": {
			"name": "Chọn 1 điều bạn cảm thấy hứng thú nhất để phát triển:",
			"isMultiChoice": false,
			"isTextQuestion": false,
			"answers": {
				"1": {
					"name": "Sự kiện mới"
				},
				"2": {
					"name": "Boss siêu khủng"
				},
				"3": {
					"name": "Ngoại trang xịn, hiệu ứng đẹp"
				},
				"4": {
					"name": "Chế độ chơi mới"
				}
			}
		},
		"1.5": {
			"name": "Nếu có điều gì bạn muốn chia sẻ về game, xin đừng ngại!",
			"isTextQuestion": true,
			"isFilterNextQuestion": false
		}
	}
}

const SurveyWorldBoss := {
	"questions": {
		"1.1": {
			"name": "Điều gì khiến bạn thích chơi Boss Thế Giới nhất?",
			"isMultiChoice": false,
			"isTextQuestion": false,
			"answers": {
				"1": {
					"name": "Phần thưởng hấp dẫn",
					"removeQuestionIds": [
						"1.1.1"
					]
				},
				"2": {
					"name": "Di chuyển bắn Boss đã tay",
					"removeQuestionIds": [
						"1.1.1"
					]
				},
				"3": {
					"name": "Muốn so tài với người chơi khác",
					"removeQuestionIds": [
						"1.1.1"
					]
				},
				"4": {
					"name": "Giải trí trong lúc rảnh, xả stress",
					"removeQuestionIds": [
						"1.1.1"
					]
				},
				"5": {
					"name": "Khác"
				}
			}
		},
		"1.1.1": {
			"name": "Điều gì khác khiến bạn thích chơi Boss Thế Giới?",
			"isTextQuestion": true,
			"isFilterNextQuestion": false
		},
		"1.2": {
			"name": "Điều gì làm bạn khó chịu nhất khi chơi Boss Thế Giới?",
			"isMultiChoice": false,
			"isTextQuestion": false,
			"answers": {
				"1": {
					"name": "Boss quá khó",
					"removeQuestionIds": [
						"1.2.1"
					]
				},
				"2": {
					"name": "Boss đơn điệu, dễ bắn quá",
					"removeQuestionIds": [
						"1.2.1"
					]
				},
				"3": {
					"name": "Được chơi ít do không đủ năng lượng",
					"removeQuestionIds": [
						"1.2.1"
					]
				},
				"4": {
					"name": "Chưa hiểu rõ các cơ chế",
					"removeQuestionIds": [
						"1.2.1"
					]
				},
				"5": {
					"name": "Khác"
				}
			}
		},
		"1.2.1": {
			"name": "Lý do khác khiến bạn khó chịu khi chơi Boss Thế Giới là gì?",
			"isTextQuestion": true,
			"isFilterNextQuestion": false
		},
		"1.3": {
			"name": "Bạn đánh giá phần thưởng khi chơi Boss Thế Giới như thế nào?",
			"isMultiChoice": false,
			"isTextQuestion": false,
			"answers": {
				"1": {
					"name": "Không đáng công"
				},
				"2": {
					"name": "Hơi thất vọng"
				},
				"3": {
					"name": "Bình thường"
				},
				"4": {
					"name": "Tạm ổn"
				},
				"5": {
					"name": "Rất xứng đáng"
				}
			}
		},
		"1.4": {
			"name": "Bạn hiểu cách để mạnh lên trong Boss Thế Giới như thế nào?",
			"isMultiChoice": false,
			"isTextQuestion": false,
			"answers": {
				"1": {
					"name": "Rất rõ"
				},
				"2": {
					"name": "Tạm hiểu"
				},
				"3": {
					"name": "Khá mơ hồ"
				},
				"4": {
					"name": "Hiểu rất ít"
				},
				"5": {
					"name": "Không hiểu gì"
				}
			}
		},
		"1.5": {
			"name": "Mức độ chơi Boss Thế Giới của bạn ra sao?",
			"isMultiChoice": false,
			"isTextQuestion": false,
			"answers": {
				"1": {
					"name": "Chơi nhiều nếu đủ năng lượng",
					"removeQuestionIds": [
						"1.5.1"
					]
				},
				"2": {
					"name": "Chơi nhiều nếu phần thưởng hấp dẫn",
					"removeQuestionIds": [
						"1.5.1"
					]
				},
				"3": {
					"name": "Chỉ chơi khi hết vàng",
					"removeQuestionIds": [
						"1.5.1"
					]
				},
				"4": {
					"name": "Chơi để giết thời gian",
					"removeQuestionIds": [
						"1.5.1"
					]
				},
				"5": {
					"name": "Khác"
				}
			}
		},
		"1.5.1": {
			"name": "Cụ thể mức độ chơi Boss Thế Giới của bạn như thế nào?",
			"isTextQuestion": true,
			"isFilterNextQuestion": false
		}
	}
}
