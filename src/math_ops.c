/* Copyright (c) 2025 Your Organization
 * SPDX-License-Identifier: Apache-2.0
 */

#include <libdemo/math_ops.h>
#include <stdint.h>
#include <limits.h>

int32_t libdemo_array_sum(const int32_t *arr, size_t len)
{
	if (arr == NULL || len == 0) {
		return 0;
	}

	int32_t sum = 0;

	for (size_t i = 0; i < len; i++) {
		sum += arr[i];
	}

	return sum;
}

int32_t libdemo_array_average(const int32_t *arr, size_t len)
{
	if (arr == NULL || len == 0) {
		return 0;
	}

	int32_t sum = libdemo_array_sum(arr, len);

	return sum / (int32_t)len;
}

int32_t libdemo_array_max(const int32_t *arr, size_t len)
{
	if (arr == NULL || len == 0) {
		return INT32_MIN;
	}

	int32_t max = arr[0];

	for (size_t i = 1; i < len; i++) {
		if (arr[i] > max) {
			max = arr[i];
		}
	}

	return max;
}

int32_t libdemo_array_min(const int32_t *arr, size_t len)
{
	if (arr == NULL || len == 0) {
		return INT32_MAX;
	}

	int32_t min = arr[0];

	for (size_t i = 1; i < len; i++) {
		if (arr[i] < min) {
			min = arr[i];
		}
	}

	return min;
}
